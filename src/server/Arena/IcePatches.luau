--!strict
--[[
	Frostpeak Pass's ice (docs/FROSTPEAK-PASS.md, "The ice"), as the server
	holds it: the room's own ice floor (`Balance.RoomConfig.ice`), stamped
	on the arena as its `Ice` attribute for every client to read
	(`Shared/Util/IceFloor`), and the patches a stomp leaves for a few
	seconds (`Balance.EnemyLunge.ice`, Rimeheart's pound), told to every
	client as they land (`Remotes.IcePatch`).

	The slide itself is the client's (`Input/IceSlide`), as a dash and a
	shove are: the server only says where the ice is. `Run/RoomController`
	starts it as a room is built and stops it when the room is cleared away.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Balance = require(ReplicatedStorage.Shared.Config.Balance)
local IceFloor = require(ReplicatedStorage.Shared.Util.IceFloor)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)

local IcePatches = {}

local icePatch = Remotes.event(Remotes.IcePatch)

local rects: { IceFloor.Rect } = {}
local patches: { IceFloor.Patch } = {}

--[[ A room has just been built: its ice floor, if it has one. ]]
function IcePatches.start(ice: { Balance.IceRect }?)
	rects = ice or {}
	table.clear(patches)
	local arena = Workspace:FindFirstChild("Arena")
	if arena then
		arena:SetAttribute("Ice", if #rects > 0 then IceFloor.encode(rects) else nil)
	end
end

--[[ The room is cleared away: every patch melts with it. ]]
function IcePatches.stop()
	table.clear(patches)
end

--[[ The floor within `radius` of `at` is ice for `seconds`. ]]
function IcePatches.add(at: Vector3, radius: number, seconds: number)
	if radius <= 0 or seconds <= 0 then
		return
	end
	local now = os.clock()
	IceFloor.prune(patches, now)
	table.insert(patches, {
		at = Vector2.new(at.X, at.Z),
		radius = radius,
		untilTime = now + seconds,
	})
	icePatch:FireAllClients(Vector3.new(at.X, 0, at.Z), radius, seconds)
end

--[[ Whether the floor at `position` is ice now. ]]
function IcePatches.on(position: Vector3): boolean
	return IceFloor.on(Vector2.new(position.X, position.Z), rects, patches, os.clock())
end

--[[ How many patches are down (for the specs). ]]
function IcePatches.count(): number
	IceFloor.prune(patches, os.clock())
	return #patches
end

return IcePatches
