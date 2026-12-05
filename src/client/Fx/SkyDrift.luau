--!strict
--[[
	The Windswept Cliffs' sky on the move (owner, 2026-12-04: "i need the
	windswept cliffs outer arena to be better", the sheet's look and then
	moving): cloud puffs drifting slowly downwind under the plateau's edge,
	and pale wind streaks blowing across past the walls. The birds are
	`Fx/ForestAmbience`'s own flocks.

	Driven by `Fx/ForestAmbience`, which builds it with the room's scenery,
	steps it and tears it down, and hands it the `Balance.Ambience` entry:
	an entry without `driftClouds` or `windStreaks` draws none of either.
	Only on this client, and at the device tier's share.

	The clouds travel at the cloud sea's height, below the room's floor, so
	one passing under the plateau goes behind its cliff and under the floor,
	which hide it; each is a few white blocks with a blue-grey underside, in
	the voxel look of the cloud sea below it. The streaks only ever run
	inside the strips past the walls (`Util/AmbienceVolumes`), so none
	crosses the fight.
]]

local Workspace = game:GetService("Workspace")

local AmbienceVolumes = require(game:GetService("ReplicatedStorage").Shared.Util.AmbienceVolumes)

local SkyDrift = {}

type Volume = AmbienceVolumes.Volume

type Cloud = { parts: { Part }, offsets: { Vector3 }, at: Vector3, speed: number }
type Streak = { parts: { Part }, live: boolean, t: number, from: Vector3 }

export type State = {
	config: any,
	volumes: { Volume },
	clouds: { Cloud },
	cloudParts: { BasePart },
	cloudFrames: { CFrame },
	streaks: { Streak },
	nextStreak: number,
}

--[[ Downwind: the way the plateau's own wind streaks blow. ]]
local WIND = Vector3.new(1, 0, 0)

local function between(range: { number }): number
	return range[1] + math.random() * (range[2] - range[1])
end

local function part(parent: Instance, size: Vector3, colour: Color3): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Size = size
	p.Color = colour
	p.Material = Enum.Material.SmoothPlastic
	p.Parent = parent
	return p
end

--[[ A fresh place for a cloud: anywhere across the sky, at the cloud sea's
     height; `upwind` starts it past the sky's upwind edge, to blow in. ]]
local function place(cloud: Cloud, c: any, upwind: boolean)
	local span: { number } = c.driftSpan
	local x = if upwind then -span[1] else (math.random() * 2 - 1) * span[1]
	cloud.at = Vector3.new(x, between(c.driftHeight), (math.random() * 2 - 1) * span[2])
	cloud.speed = between(c.driftSpeed)
end

local function makeCloud(parent: Instance, c: any): Cloud
	local size = between(c.driftSize)
	local parts: { Part } = {}
	local offsets: { Vector3 } = {}
	local function block(dims: Vector3, colour: Color3, offset: Vector3)
		local p = part(parent, dims, colour)
		p.Name = "DriftCloud"
		table.insert(parts, p)
		table.insert(offsets, offset)
	end
	--[[ Blocks, as the cloud sea is voxels (owner, 2026-12-04: round
	     puffs "looks ai"): a flat white body, its blue-grey underside a
	     step in from its edge, and two or three smaller blocks heaped on
	     top, each a little whiter. ]]
	local depth = size * 0.6
	block(Vector3.new(size, 1.2, depth), c.driftColor, Vector3.zero)
	block(Vector3.new(size * 0.8, 0.8, depth * 0.75), c.driftShade, Vector3.new(0, -1, 0))
	for i = 1, math.random(2, 3) do
		local w = size * (0.3 + math.random() * 0.25)
		local d = depth * (0.45 + math.random() * 0.3)
		local h = 1 + (i % 2)
		block(
			Vector3.new(w, h, d),
			c.driftColor,
			Vector3.new(
				(math.random() - 0.5) * (size - w),
				0.6 + h / 2,
				(math.random() - 0.5) * (depth - d)
			)
		)
	end
	local cloud = { parts = parts, offsets = offsets, at = Vector3.zero, speed = 0 }
	place(cloud, c, false)
	return cloud
end

function SkyDrift.build(
	parent: Instance,
	c: any,
	share: (number) -> number,
	volumes: { Volume }
): State?
	local cloudCount = share(c.driftClouds or 0)
	local streakCount = share(c.windStreaks or 0)
	if cloudCount <= 0 and streakCount <= 0 then
		return nil
	end
	local state: State = {
		config = c,
		volumes = volumes,
		clouds = {},
		cloudParts = {},
		cloudFrames = {},
		streaks = {},
		nextStreak = 1,
	}
	for _ = 1, cloudCount do
		local cloud = makeCloud(parent, c)
		table.insert(state.clouds, cloud)
		for _, p in cloud.parts do
			table.insert(state.cloudParts, p)
			table.insert(state.cloudFrames, CFrame.identity)
		end
	end
	for _ = 1, streakCount do
		local lines: { Part } = {}
		--[[ Two lines side by side, the sheet's double swoosh. ]]
		for _ = 1, 2 do
			local p = part(parent, Vector3.new(1, 0.14, 0.28), c.streakColor)
			p.Name = "WindStreak"
			p.Material = Enum.Material.Neon
			p.Transparency = 1
			table.insert(lines, p)
		end
		table.insert(state.streaks, { parts = lines, live = false, t = 0, from = Vector3.zero })
	end
	return state
end

--[[ A strip past the walls, weighted by its floor, and a start in it from
     which the whole run downwind stays inside it. ]]
local function streakStart(state: State, length: number): Vector3?
	local total = 0
	for _, v in state.volumes do
		total += v.size.X * v.size.Z
	end
	local pick = math.random() * total
	for _, v in state.volumes do
		pick -= v.size.X * v.size.Z
		if pick <= 0 then
			local run = state.config.streakTravel + length
			local room = v.size.X - run
			if room <= 0 then
				return nil
			end
			return Vector3.new(
				v.centre.X - v.size.X / 2 + math.random() * room,
				between(state.config.streakHeight),
				v.centre.Z + (math.random() - 0.5) * v.size.Z
			)
		end
	end
	return nil
end

function SkyDrift.step(state: State, dt: number)
	local c = state.config

	-- Clouds: downwind at their own pace, back in upwind once past the sky.
	local k = 0
	for _, cloud in state.clouds do
		cloud.at += WIND * cloud.speed * dt
		if cloud.at.X > c.driftSpan[1] then
			place(cloud, c, true)
		end
		for i, p in cloud.parts do
			k += 1
			state.cloudParts[k] = p
			state.cloudFrames[k] = CFrame.new(cloud.at + cloud.offsets[i])
		end
	end
	if k > 0 then
		Workspace:BulkMoveTo(
			state.cloudParts,
			state.cloudFrames,
			Enum.BulkMoveMode.FireCFrameChanged
		)
	end

	-- Streaks: one now and then, sliding downwind, in and out.
	state.nextStreak -= dt
	if state.nextStreak <= 0 then
		state.nextStreak = between(c.streakEvery)
		for _, streak in state.streaks do
			if not streak.live then
				local length = between(c.streakLength)
				local from = streakStart(state, length)
				if from then
					streak.live = true
					streak.t = 0
					streak.from = from
					for i, p in streak.parts do
						p.Size =
							Vector3.new(length * (if i == 1 then 1 else 0.7), p.Size.Y, p.Size.Z)
					end
				end
				break
			end
		end
	end
	for _, streak in state.streaks do
		if not streak.live then
			continue
		end
		streak.t += dt
		local along = streak.t / c.streakTime
		if along >= 1 then
			streak.live = false
			for _, p in streak.parts do
				p.Transparency = 1
			end
			continue
		end
		local fade =
			math.max(math.clamp(1 - along / 0.2, 0, 1), math.clamp((along - 0.6) / 0.4, 0, 1))
		local head = streak.from + WIND * (c.streakTravel * along)
		for i, p in streak.parts do
			local lift = if i == 1 then 0 else 0.6
			local lag = if i == 1 then 0 else 1.2
			p.CFrame = CFrame.new(
				head
					+ Vector3.new(
						p.Size.X / 2 - lag,
						lift + 0.25 * math.sin(along * math.pi * 2),
						lift
					)
			)
			p.Transparency = 0.15 + 0.85 * fade
		end
	end
end

return SkyDrift
