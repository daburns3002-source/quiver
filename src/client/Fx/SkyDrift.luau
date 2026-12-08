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

	The clouds travel just over the cloud sea's highest banks, below the
	room's floor; each is a few white blocks with a blue-grey underside, in
	the voxel look of the cloud sea below it. The streaks only ever run
	inside the strips past the walls (`Util/AmbienceVolumes`), so none
	crosses the fight.

	Neither ever passes through the scenery (`Util/SkyLanes`, 2026-12-07;
	owner, on a phone: "there is still major clipping on the arena and
	outer arena"): a cloud lives in one stretch of clear air, between two
	spires or a spire and the plateau's cliff, fading in at its upwind end
	and out before the downwind one, and a streak only starts where its
	whole run is clear. They used to blow straight across, through the
	slate.
]]

local Workspace = game:GetService("Workspace")

local AmbienceVolumes = require(game:GetService("ReplicatedStorage").Shared.Util.AmbienceVolumes)
local SkyLanes = require(game:GetService("ReplicatedStorage").Shared.Util.SkyLanes)

local SkyDrift = {}

type Volume = AmbienceVolumes.Volume

type Cloud = {
	parts: { Part },
	offsets: { Vector3 },
	size: number,
	at: Vector3,
	speed: number,
	--[[ The stretch of clear air it lives in (its centre's X), whether it
	     has one, how hidden it is drawn (1 = not at all) and how long
	     until it looks for air again. ]]
	from: number,
	to: number,
	live: boolean,
	hidden: number,
	retry: number,
}
type Streak = { parts: { Part }, live: boolean, t: number, from: Vector3 }

export type State = {
	config: any,
	volumes: { Volume },
	--[[ What nothing here may pass through: the scenery and the room. ]]
	boxes: { SkyLanes.Box },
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

--[[ A fresh stretch of clear air for a cloud, somewhere across the sky:
     `anywhere` starts it part-way along (the sky as a room opens),
     otherwise at the stretch's upwind end, to fade in. A few tries; with
     none found it stays hidden and looks again in a second. ]]
local function place(state: State, cloud: Cloud, anywhere: boolean)
	local c = state.config
	local span: { number } = c.driftSpan
	cloud.live = false
	cloud.retry = 1
	for _ = 1, 6 do
		local y = between(c.driftHeight)
		local z = (math.random() * 2 - 1) * span[2]
		local runs = SkyLanes.cloudRuns(state.boxes, c, cloud.size, y, z)
		if #runs > 0 then
			local run = runs[math.random(1, #runs)]
			cloud.from = run.from
			cloud.to = run.to
			local x = if anywhere then run.from + math.random() * (run.to - run.from) else run.from
			cloud.at = Vector3.new(x, y, z)
			cloud.speed = between(c.driftSpeed)
			cloud.live = true
			return
		end
	end
end

--[[ How hidden a cloud is where it stands: fading in over the first
     `driftFade` studs of its stretch and out over the last. ]]
local function hiddenAt(cloud: Cloud, c: any): number
	if not cloud.live then
		return 1
	end
	local edge = math.min(cloud.at.X - cloud.from, cloud.to - cloud.at.X)
	return 1 - math.clamp(edge / c.driftFade, 0, 1)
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
	--[[ Its reach is `Util/SkyLanes`' cloud box, which keeps it clear of
	     the scenery: change the two together. ]]
	local depth = size * SkyLanes.cloudDepth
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
	for _, p in parts do
		p.Transparency = 1
	end
	return {
		parts = parts,
		offsets = offsets,
		size = size,
		at = Vector3.zero,
		speed = 0,
		from = 0,
		to = 0,
		live = false,
		hidden = 1,
		retry = 0,
	}
end

function SkyDrift.build(
	parent: Instance,
	c: any,
	share: (number) -> number,
	volumes: { Volume },
	boxes: { SkyLanes.Box }
): State?
	local cloudCount = share(c.driftClouds or 0)
	local streakCount = share(c.windStreaks or 0)
	if cloudCount <= 0 and streakCount <= 0 then
		return nil
	end
	local state: State = {
		config = c,
		volumes = volumes,
		boxes = boxes,
		clouds = {},
		cloudParts = {},
		cloudFrames = {},
		streaks = {},
		nextStreak = 1,
	}
	for _ = 1, cloudCount do
		local cloud = makeCloud(parent, c)
		place(state, cloud, true)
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
local function streakPick(state: State, length: number): Vector3?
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

--[[ A start whose whole run meets no scenery, or none this time. ]]
local function streakStart(state: State, length: number): Vector3?
	for _ = 1, 5 do
		local from = streakPick(state, length)
		if from then
			local min, max = SkyLanes.streakBox(from, length, state.config.streakTravel)
			if SkyLanes.clear(state.boxes, min, max) then
				return from
			end
		end
	end
	return nil
end

function SkyDrift.step(state: State, dt: number)
	local c = state.config

	--[[ Clouds: downwind at their own pace along their stretch of clear
	     air, then to a fresh one. ]]
	local k = 0
	for _, cloud in state.clouds do
		if cloud.live then
			cloud.at += WIND * cloud.speed * dt
			if cloud.at.X >= cloud.to then
				place(state, cloud, false)
			end
		else
			cloud.retry -= dt
			if cloud.retry <= 0 then
				place(state, cloud, false)
			end
		end
		local hidden = hiddenAt(cloud, c)
		if
			math.abs(hidden - cloud.hidden) > 0.01 or (hidden ~= cloud.hidden and hidden % 1 == 0)
		then
			cloud.hidden = hidden
			for _, p in cloud.parts do
				p.Transparency = hidden
			end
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
