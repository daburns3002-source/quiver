--!strict
--[[
	Walking on Frostpeak Pass's ice (docs/FROSTPEAK-PASS.md, "The ice").

	On ice a player's velocity moves toward what they ask for a little each
	frame in place of at once (`Shared/Util/IceFloor.glide`,
	`Balance.Ice.grip`): starting is slow, turning swings wide, and letting
	go carries them on about three studs.

	While the stick is held that velocity drives the Humanoid, as walking
	does. Once it is let go the Humanoid is told to stand (`MoveDirection`
	zero), so the server and the client both start firing at once
	(non-negotiable 6: fire resumes within a frame of release), and the
	slide is carried by a LinearVelocity on the root instead. Walls and
	cover stop it as they stop anything the physics moves.

	A state machine like `Shove` and `Dash`; `MoveController` steps it.
	Where the ice is comes from the server: the arena's `Ice` attribute for
	the room's own floor, `Remotes.IcePatch` for a stomp's patch.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Balance = require(ReplicatedStorage.Shared.Config.Balance)
local IceFloor = require(ReplicatedStorage.Shared.Util.IceFloor)

local IceSlide = {}

local rects: { IceFloor.Rect } = {}
local patches: { IceFloor.Patch } = {}
local velocity = Vector3.zero

local mover: LinearVelocity? = nil
local moverAttachment: Attachment? = nil
local moverRoot: BasePart? = nil

--[[ Enough to carry a character against the Humanoid's own braking; a
     wall still stops it. ]]
local MOVER_FORCE = 60000

local function release()
	if mover then
		mover:Destroy()
		mover = nil
	end
	if moverAttachment then
		moverAttachment:Destroy()
		moverAttachment = nil
	end
	moverRoot = nil
end

local function carry(root: BasePart, flat: Vector3)
	local held = mover
	if held and moverRoot == root and held.Parent == root then
		held.PlaneVelocity = Vector2.new(flat.X, flat.Z)
		return
	end
	do
		release()
		local attachment = Instance.new("Attachment")
		attachment.Name = "IceSlide"
		attachment.Parent = root
		local made = Instance.new("LinearVelocity")
		made.Name = "IceSlide"
		made.Attachment0 = attachment
		made.RelativeTo = Enum.ActuatorRelativeTo.World
		made.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
		made.PrimaryTangentAxis = Vector3.xAxis
		made.SecondaryTangentAxis = Vector3.zAxis
		made.ForceLimitsEnabled = true
		made.MaxForce = MOVER_FORCE
		made.Parent = root
		made.PlaneVelocity = Vector2.new(flat.X, flat.Z)
		mover, moverAttachment, moverRoot = made, attachment, root
	end
end

--[[ The room's own ice, from the arena's `Ice` attribute (nil: none). A new
     room also melts every patch. ]]
function IceSlide.setRoom(text: string?)
	rects = IceFloor.decode(text)
	table.clear(patches)
end

--[[ A stomp's patch (`Remotes.IcePatch`). ]]
function IceSlide.addPatch(now: number, at: Vector3, radius: number, seconds: number)
	IceFloor.prune(patches, now)
	table.insert(patches, {
		at = Vector2.new(at.X, at.Z),
		radius = radius,
		untilTime = now + seconds,
	})
end

--[[ Whether `position` is on this player's Snowbud's packed snow
     (`RunSession.packSnow`: `PackedSnow` is its centre with the radius in
     Y, `PackedSnowUntil` the server time it lasts to). ]]
local function onPackedSnow(position: Vector3): boolean
	local player = Players.LocalPlayer
	local untilTime = player:GetAttribute("PackedSnowUntil")
	local patch = player:GetAttribute("PackedSnow")
	if type(untilTime) ~= "number" or typeof(patch) ~= "Vector3" then
		return false
	end
	if Workspace:GetServerTimeNow() >= untilTime then
		return false
	end
	local away = Vector3.new(position.X - patch.X, 0, position.Z - patch.Z)
	return away.Magnitude <= patch.Y
end

--[[ Whether the floor under `position` is ice. Packed snow over it is
     sure footing. ]]
function IceSlide.onIce(now: number, position: Vector3): boolean
	if not IceFloor.on(Vector2.new(position.X, position.Z), rects, patches, now) then
		return false
	end
	return not onPackedSnow(position)
end

--[[ Whether a slide is carrying the body with the stick let go. ]]
function IceSlide.sliding(): boolean
	return mover ~= nil
end

--[[ Something else moves the body now (a dash, a shove, a card screen):
     any slide ends where it is. ]]
function IceSlide.reset()
	velocity = Vector3.zero
	release()
end

--[[
	One frame of walking. `wish` is the flat velocity the feet ask for (the
	stick's direction times the walking speed; zero when let go). Returns
	the direction and the speed to drive the Humanoid with.

	Off the ice that is `wish` itself. On it, the gliding velocity while the
	stick is held; let go, it is zero (the Humanoid stands and the weapon
	fires) while the mover carries the body on.
]]
function IceSlide.step(
	now: number,
	deltaTime: number,
	root: BasePart,
	wish: Vector3
): (Vector3, number)
	local asked = wish.Magnitude
	if not IceSlide.onIce(now, root.Position) then
		velocity = wish
		release()
		return if asked > 1e-3 then wish.Unit else Vector3.zero, asked
	end

	velocity = IceFloor.glide(velocity, wish, Balance.Ice.grip, deltaTime)
	local speed = velocity.Magnitude
	if asked > 1e-3 then
		release()
		return if speed > 1e-3 then velocity.Unit else wish.Unit, speed
	end

	if speed <= Balance.Ice.rest then
		velocity = Vector3.zero
		release()
	else
		carry(root, velocity)
	end
	return Vector3.zero, 0
end

return IceSlide
