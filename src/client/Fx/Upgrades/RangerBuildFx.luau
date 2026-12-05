--!strict
--[[
	The Ranger's class upgrades of 2026-10-27, drawn big
	(`Combat/ClassUpgrades` decides every hit):

	- Phoenix Arrow (Mythic): the phoenix itself rides the arrow the server
	  sends with the "Phoenix" look: a blocky firebird, wings beating, its
	  tips cycling the rainbow (rule 12), shedding embers, lighting the room;
	  behind it the ground burns in flickering flame cubes for as long as
	  the server's fire hurts. A flash and a kick at the bow as it leaves.
	- Rain of Arrows (Legendary): a golden arrow shoots up out of the bow
	  with a flash in the sky, a gold ring closes on the target, then the
	  rain: each arrow drops from the sky onto the very spot the server
	  strikes, kicks up dust and sticks a moment.

	Presentation only.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Balance = require(ReplicatedStorage.Shared.Config.Balance)
local FxEvents = require(script.Parent.FxEvents)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local SoundFx = require(script.Parent.Parent.SoundFx)
local TopDownCamera = require(script.Parent.Parent.Parent.Camera.TopDownCamera)
local UpgradeFx = require(script.Parent.UpgradeFx)
local Voxel = require(script.Parent.Voxel)

local RangerBuildFx = {}

local FIRE = {
	Color3.fromRGB(255, 90, 30),
	Color3.fromRGB(255, 160, 40),
	Color3.fromRGB(255, 225, 90),
}
--[[ Sunfire Phoenix (docs/EVOLUTIONS.md): white-gold fire. ]]
local SUNFIRE = {
	Color3.fromRGB(255, 190, 50),
	Color3.fromRGB(255, 232, 140),
	Color3.fromRGB(255, 252, 225),
}
local GOLD = Color3.fromRGB(255, 205, 70)
local DUST = { Color3.fromRGB(196, 170, 120), Color3.fromRGB(150, 128, 92) }

--[[ One patch of the phoenix's burning ground: flame cubes licking up for
     `life` seconds, then shrinking away. ]]
local function firePatch(at: Vector3, radius: number, life: number, fire: { Color3 }?)
	local colours = fire or FIRE
	local count = Voxel.share(5)
	local flames: { { part: Part, x: number, z: number, phase: number } } = {}
	for index = 1, count do
		local angle = math.random() * math.pi * 2
		local r = radius * 0.7 * math.sqrt(math.random())
		local part = Voxel.cube(0.7, colours[(index - 1) % #colours + 1], true)
		table.insert(flames, {
			part = part,
			x = at.X + math.cos(angle) * r,
			z = at.Z + math.sin(angle) * r,
			phase = math.random() * 3,
		})
	end
	local scorch =
		Voxel.cube(Vector3.new(radius * 1.6, 0.08, radius * 1.6), Color3.fromRGB(40, 22, 18))
	scorch.CFrame = CFrame.new(at.X, 0.06, at.Z) * CFrame.Angles(0, math.random() * 3, 0)
	scorch.Transparency = 0.35
	local elapsed = 0
	Voxel.run(life, function(t, dt)
		elapsed += dt
		local fade = if t > 0.8 then (1 - t) / 0.2 else 1
		for _, flame in flames do
			-- each flame climbs and drops back, stepped like a voxel fire
			local cycle = (elapsed * 2.2 + flame.phase) % 1
			local height = math.floor(cycle * 4) / 4 * 1.6 * fade
			local size = (0.9 - cycle * 0.5) * fade
			flame.part.Size = Vector3.one * math.max(0.05, size)
			flame.part.CFrame = CFrame.new(flame.x, 0.35 + height, flame.z)
				* CFrame.Angles(0, elapsed * 2 + flame.phase, 0)
			flame.part.Color = colours[math.floor(cycle * #colours) % #colours + 1]
		end
		scorch.Transparency = 0.35 + 0.65 * (1 - fade)
		return nil
	end, function()
		for _, flame in flames do
			flame.part:Destroy()
		end
		scorch:Destroy()
	end)
end

--[[ The phoenix: a body of fire cubes round the arrow, a gold beak, two
     beating wings of three blocks each and a tail; returns the model and
     a function posing it at a frame for a time. ]]
local function buildPhoenix(
	fire: { Color3 },
	k: number
): (Model, (frame: CFrame, time: number) -> ())
	local model = Instance.new("Model")
	model.Name = "Phoenix"
	model.Parent = Voxel.folder()
	local body = Voxel.cube(Vector3.new(1.3, 1.1, 2.4) * k, fire[2], true, model)
	local head = Voxel.cube(Vector3.new(0.9, 0.9, 0.9) * k, fire[3], true, model)
	local beak =
		Voxel.cube(Vector3.new(0.4, 0.4, 0.7) * k, Color3.fromRGB(255, 200, 40), false, model)
	local crest = Voxel.cube(Vector3.new(0.25, 0.7, 0.5) * k, fire[1], true, model)
	local wings: { Part } = {}
	for side = -1, 1, 2 do
		for segment = 1, 3 do
			local wing = Voxel.cube(
				Vector3.new(1.1, 0.25, 1.3 - segment * 0.25) * k,
				fire[segment],
				true,
				model
			)
			wing:SetAttribute("Side", side)
			wing:SetAttribute("Segment", segment)
			table.insert(wings, wing)
		end
	end
	local tail: { Part } = {}
	for segment = 1, 4 do
		table.insert(
			tail,
			Voxel.cube(
				Vector3.one * (0.8 - segment * 0.12) * k,
				fire[(segment % 3) + 1],
				true,
				model
			)
		)
	end
	Voxel.light(body, fire[2], 16 * k, 3)

	local embers = Instance.new("ParticleEmitter")
	embers.Color = ColorSequence.new(fire[3], fire[1])
	embers.LightEmission = 1
	embers.Size = NumberSequence.new(0.5, 0)
	embers.Lifetime = NumberRange.new(0.3, 0.6)
	embers.Speed = NumberRange.new(1, 4)
	embers.SpreadAngle = Vector2.new(180, 180)
	embers.Rate = 60 * Voxel.share(10) / 10
	embers.Parent = body

	local function pose(frame: CFrame, time: number)
		body.CFrame = frame
		head.CFrame = frame * CFrame.new(0, 0.35 * k, -1.5 * k)
		beak.CFrame = frame * CFrame.new(0, 0.3 * k, -2.15 * k)
		crest.CFrame = frame * CFrame.new(0, 1 * k, -1.3 * k) * CFrame.Angles(math.rad(-25), 0, 0)
		local flap = math.sin(time * 18) * math.rad(35)
		for _, wing in wings do
			local side = wing:GetAttribute("Side") :: number
			local segment = wing:GetAttribute("Segment") :: number
			-- each segment further out, bending more with the beat
			local angle = flap * (0.6 + segment * 0.25)
			local out = 0.65 + (segment - 0.5) * 1.0
			wing.CFrame = frame
				* CFrame.new((side * 0.6) * k, 0.2 * k, (0.1 + segment * 0.25) * k)
				* CFrame.Angles(0, 0, side * angle)
				* CFrame.new((side * out) * k, 0, 0)
			-- the outermost blocks cycle the rainbow: a Mythic's glow
			if segment == 3 then
				wing.Color = Voxel.rainbow(time, if side > 0 then 0 else 0.5)
			end
		end
		for index, piece in tail do
			local sway = math.sin(time * 10 - index) * 0.25 * index
			piece.CFrame = frame * CFrame.new(sway * k, 0.1 * k, (1.2 + index * 0.65) * k)
		end
	end
	return model, pose
end

local function onLaunched(part: BasePart, _pool: string, aim: Vector3, _from: Model?, look: string?)
	if look ~= "Phoenix" and look ~= "Sunfire" then
		return
	end
	local config = Balance.Player.phoenix
	--[[ Sunfire Phoenix: a bigger, white-gold bird and wider, longer fire. ]]
	local sunfire = look == "Sunfire"
	local evolved = Balance.Player.evolutions.sunfire
	local colours = if sunfire then SUNFIRE else FIRE
	local trailRadius = if sunfire then evolved.trailRadius else config.trailRadius
	local trailDuration = if sunfire then evolved.trailDuration else config.trailDuration
	local model, pose = buildPhoenix(colours, if sunfire then evolved.scale else 1)
	local heading = Vector3.new(aim.X, 0, aim.Z).Unit
	SoundFx.play("fx_phoenix")
	Voxel.flash(part.Position, 4, colours[2], 0.3)
	Voxel.burst(part.Position, 14, colours, 12, 0.6, 0.5, 6)
	TopDownCamera.shake(0.25, 0.2)

	local started = os.clock()
	local lastDrop = part.Position
	local dropped = 0
	Voxel.run(math.huge, function()
		if not part.Parent then
			return false
		end
		local position = part.Position
		local time = os.clock() - started
		-- a little lift and roll, so it flies rather than slides
		local frame = CFrame.lookAt(position, position + heading)
			* CFrame.new(0, 0.4 + math.sin(time * 9) * 0.25, 0)
			* CFrame.Angles(0, 0, math.sin(time * 6) * 0.25)
		pose(frame, time)
		-- the ground burns where it passed, patch by patch as the server's
		local travelled = Vector3.new(position.X - lastDrop.X, 0, position.Z - lastDrop.Z).Magnitude
		if travelled >= config.trailStep or dropped == 0 then
			dropped += 1
			lastDrop = position
			firePatch(position, trailRadius, trailDuration, colours)
		end
		return nil
	end, function()
		-- it bursts into embers where it ends
		local at = model:FindFirstChildWhichIsA("BasePart") :: BasePart?
		if at then
			Voxel.burst(at.Position, 18, colours, 14, 0.7, 0.6, 8)
			Voxel.flash(at.Position, 5, colours[3], 0.35)
		end
		model:Destroy()
	end)
end

--[[ Rain of Arrows: the arrow up, the ring, the rain. ]]
local function onRain(
	origin: Vector3,
	target: Vector3,
	points: { Vector3 },
	delay: number,
	stagger: number,
	radius: number
)
	SoundFx.play("fx_arrow_rain")
	local SKY = 28
	-- the golden arrow shooting straight up out of the bow
	local up = Voxel.arrow(1.3, GOLD)
	Voxel.flash(origin, 2.5, GOLD, 0.25)
	local rise = math.min(delay * 0.6, 0.4)
	Voxel.run(rise, function(t)
		local height = origin.Y + SKY * (t ^ 0.6)
		up:PivotTo(
			CFrame.lookAt(
				Vector3.new(origin.X, height, origin.Z),
				Vector3.new(origin.X, height + 1, origin.Z)
			)
		)
		return nil
	end, function()
		Voxel.flash(Vector3.new(origin.X, origin.Y + SKY, origin.Z), 6, GOLD, 0.35)
		up:Destroy()
	end)

	-- a gold ring of cubes closing on the target until the rain lands
	local n = Voxel.share(20)
	local marks: { Part } = {}
	for index = 1, n do
		table.insert(
			marks,
			Voxel.cube(0.6, if index % 2 == 0 then GOLD else Color3.fromRGB(255, 240, 180), true)
		)
	end
	local last = delay + stagger * (#points - 1) + 0.2
	Voxel.run(last, function(t)
		local close = math.clamp(t * last / delay, 0, 1)
		local r = radius * (1.25 - 0.25 * close)
		for index, mark in marks do
			local angle = (index / n) * math.pi * 2 + t * 2
			mark.CFrame = CFrame.new(
				target.X + math.cos(angle) * r,
				0.3,
				target.Z + math.sin(angle) * r
			) * CFrame.Angles(0, -angle, 0)
			mark.Transparency = if t > 0.85 then (t - 0.85) / 0.15 else 0.1
		end
		return nil
	end, function()
		for _, mark in marks do
			mark:Destroy()
		end
	end)

	-- each arrow drops from the sky onto its own spot, landing as it strikes
	local FALL = 0.22
	for index, point in points do
		local lands = delay + (index - 1) * stagger
		task.delay(math.max(0, lands - FALL), function()
			local arrow = Voxel.arrow(1.1, GOLD)
			local from = Vector3.new(point.X + 2, SKY, point.Z + 3)
			local to = Vector3.new(point.X, 0.9, point.Z)
			local heading = (to - from).Unit
			Voxel.run(FALL, function(t)
				arrow:PivotTo(CFrame.lookAt(from:Lerp(to, t), from:Lerp(to, t) + heading))
				return nil
			end, function()
				Voxel.burst(point, 5, DUST, 6, 0.45, 0.35, 5)
				Voxel.flash(Vector3.new(point.X, 0.5, point.Z), 1.6, GOLD, 0.2)
				-- stuck a moment, then gone
				Voxel.run(0.7, function(t)
					for _, piece in arrow:GetChildren() do
						if piece:IsA("BasePart") then
							piece.LocalTransparencyModifier = math.clamp((t - 0.6) / 0.4, 0, 1)
						end
					end
					return nil
				end, function()
					arrow:Destroy()
				end)
			end)
		end)
	end
	task.delay(delay, function()
		TopDownCamera.shake(0.2, delay + stagger * #points)
	end)
end

--[[ The last volley's aim: Windrunner's streaks trail back along it and the
     ghost archer stands behind it, rather than in front of the player. The
     client already hears this (`FxEvents.fired`); nothing new is sent. ]]
local lastAim = Vector3.new(0, 0, -1)

--[[ Windrunner ]]

local WIND = { Color3.fromRGB(205, 240, 255), Color3.fromRGB(150, 205, 240) }
--[[ Seconds between streaks while the stacks are full. ]]
local STREAK_EVERY = 0.14

local windFull = false
local windNext = 0

--[[
	Wind off the player while Windrunner is at full stacks.

	Only at full: the card banks a stack on every volley, so drawing each one
	would be a flicker nobody could read. Full is the state worth seeing, and
	it is the moment the sound plays too.
]]
local function windStep()
	local root = UpgradeFx.root()
	if UpgradeFx.level("Windrunner") <= 0 or not root then
		windFull = false
		return
	end
	local stacks = Players.LocalPlayer:GetAttribute("Windrunner")
	stacks = if type(stacks) == "number" then stacks else 0
	local full = stacks >= Balance.Player.windrunner.maxStacks
	if full and not windFull then
		SoundFx.play("fx_windrunner")
		Voxel.burst(root.Position, 6, WIND, 8, 0.4, 0.3, 4)
	end
	windFull = full
	if not full then
		return
	end
	local now = os.clock()
	if now < windNext then
		return
	end
	windNext = now + STREAK_EVERY
	--[[ One short streak a time, trailing off the player and fading: cheap
	     enough to run for as long as the stacks hold. ]]
	local streak =
		Voxel.cube(Vector3.new(0.18, 0.18, 1.6), WIND[(os.clock() * 7 % 2) // 1 + 1], true)
	streak.Transparency = 0.3
	local from = root.Position + Vector3.new((math.random() - 0.5) * 2.2, math.random() * 1.6, 0)
	local heading = UpgradeFx.flat(lastAim)
	Voxel.run(0.3, function(t)
		streak.CFrame = CFrame.lookAt(from - heading * (t * 2.6), from - heading * (t * 2.6 + 1))
		streak.Transparency = 0.3 + 0.7 * t
		return nil
	end, function()
		streak:Destroy()
	end)
end

--[[ Thornfall ]]

--[[ The arrows a kill plants, standing in the body until they fire. ]]
local function onThornfall(at: Vector3, count: number)
	SoundFx.play("fx_thornfall")
	local config = Balance.Player.thornfall
	local planted: { Model } = {}
	for index = 1, count do
		local angle = (index - 1) / count * math.pi * 2
		local arrow = Voxel.arrow(0.8)
		local heading = Vector3.new(math.cos(angle), 0, math.sin(angle))
		--[[ Standing in the ground nose-up, leaning the way it will fire. ]]
		arrow:PivotTo(
			CFrame.lookAt(
				at + heading * 0.5 + Vector3.new(0, 0.5, 0),
				at + heading + Vector3.new(0, 1.6, 0)
			)
		)
		table.insert(planted, arrow)
	end
	Voxel.burst(at, 5, DUST, 7, 0.4, 0.3, 4)
	--[[ They stand for the server's own delay, then leave: the real arrows
	     the server fires take over from here, so these only cover the wait. ]]
	task.delay(config.delay, function()
		for _, arrow in planted do
			arrow:Destroy()
		end
		Voxel.flash(at + Vector3.new(0, 0.6, 0), 2.2, GOLD, 0.14)
	end)
end

--[[ Headhunter ]]

--[[ The marked shot: a gold ring snapping shut on the bow as it looses. ]]
local function onHeadhunter(origin: Vector3)
	SoundFx.play("fx_headhunter")
	Voxel.flash(origin, 1.6, GOLD, 0.14)
	local n = Voxel.share(6)
	local marks: { Part } = {}
	for _ = 1, n do
		local cube = Voxel.cube(0.22, GOLD, true)
		cube.Transparency = 0.15
		table.insert(marks, cube)
	end
	Voxel.run(0.26, function(t)
		local radius = 1.5 * (1 - t) + 0.25
		for index, cube in marks do
			local angle = (index - 1) / #marks * math.pi * 2 + t * 2.2
			cube.CFrame = CFrame.new(
				origin + Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius)
			)
			cube.Transparency = 0.15 + 0.85 * t
		end
		return nil
	end, function()
		for _, cube in marks do
			cube:Destroy()
		end
	end)
end

--[[ Ghost Quiver ]]

local SPIRIT = Color3.fromRGB(150, 225, 255)
local SPIRIT_DEEP = Color3.fromRGB(70, 150, 205)
--[[ How long the draw arm takes to snap forward on a release. ]]
local RELEASE = 0.16

type Ghost = {
	model: Model,
	parts: { BasePart },
	bowArm: BasePart,
	drawArm: BasePart,
	shownAt: number,
	releasedAt: number,
}

local ghost: Ghost? = nil

--[[
	A spectral archer, nine cubes of it.

	Kept to nine because part count, not triangles, is what costs on a phone
	(docs/NEXT.md): every part here is posed each frame. All of it is Neon
	and half transparent, so it reads as a spirit rather than a second
	player, and it never collides or takes a hit.
]]
local function buildGhost(): Ghost
	local model = Instance.new("Model")
	model.Name = "GhostArcher"
	local function piece(size: Vector3, colour: Color3): BasePart
		local part = Voxel.cube(size, colour, true, model)
		part.Transparency = 0.45
		return part
	end
	local body = piece(Vector3.new(1.1, 1.5, 0.6), SPIRIT_DEEP)
	local head = piece(Vector3.new(0.75, 0.7, 0.75), SPIRIT)
	local hood = piece(Vector3.new(0.95, 0.35, 0.95), SPIRIT_DEEP)
	local bowArm = piece(Vector3.new(0.9, 0.26, 0.26), SPIRIT)
	local drawArm = piece(Vector3.new(0.8, 0.26, 0.26), SPIRIT)
	local bowTop = piece(Vector3.new(0.2, 0.9, 0.2), SPIRIT)
	local bowMid = piece(Vector3.new(0.2, 0.5, 0.2), SPIRIT)
	local bowLow = piece(Vector3.new(0.2, 0.9, 0.2), SPIRIT)
	--[[ No legs: it trails off into a wisp, which is cheaper than legs and
	     reads better for something that has no feet on the ground. ]]
	local wisp = piece(Vector3.new(0.8, 0.9, 0.5), SPIRIT_DEEP)
	Voxel.light(body, SPIRIT, 8, 1.1)
	model.PrimaryPart = body
	model.Parent = Voxel.folder()
	return {
		model = model,
		parts = { body, head, hood, bowArm, drawArm, bowTop, bowMid, bowLow, wisp },
		bowArm = bowArm,
		drawArm = drawArm,
		shownAt = os.clock(),
		releasedAt = -1,
	}
end

local function dropGhost()
	local held = ghost
	if not held then
		return
	end
	ghost = nil
	for _, part in held.parts do
		part:Destroy()
	end
	held.model:Destroy()
end

--[[
	Holds the archer behind the player and poses it.

	Its own frame, not the character's: it hangs `behind` studs back along
	the last aim, so it is always the shoulder you are not looking over,
	and it bobs on its own phase so it never looks welded on.
]]
local function ghostStep()
	local root = UpgradeFx.root()
	if UpgradeFx.level("GhostQuiver") <= 0 or not root then
		dropGhost()
		return
	end
	--[[ Spelled out rather than `held = held or buildGhost()`, so the type
	     is `Ghost` and not `Ghost?` for the posing below. ]]
	local held: Ghost
	local standing = ghost
	if standing then
		held = standing
	else
		held = buildGhost()
		ghost = held
	end
	local now = os.clock()
	local config = Balance.Player.ghostQuiver
	local aim = UpgradeFx.flat(lastAim)
	local centre = root.Position - aim * config.behind + Vector3.new(0, 0.35, 0)
	local bob = math.sin(now * 2.1) * 0.18
	local base =
		CFrame.lookAt(centre + Vector3.new(0, bob, 0), centre + aim + Vector3.new(0, bob, 0))

	--[[ Fading in over its first moment, so it arrives rather than
	     appearing: a drafted card should feel like something joining. ]]
	local arrive = math.clamp((now - held.shownAt) / 0.35, 0, 1)
	for _, part in held.parts do
		part.Transparency = 1 - 0.55 * arrive
	end

	held.parts[1].CFrame = base
	held.parts[2].CFrame = base * CFrame.new(0, 1.1, 0)
	held.parts[3].CFrame = base * CFrame.new(0, 1.5, 0)
	--[[ The bow arm is out toward the aim; the draw arm is back at the ear
	     and snaps forward as the volley goes. ]]
	held.bowArm.CFrame = base * CFrame.new(0.55, 0.45, -0.35) * CFrame.Angles(0, 0.4, 0)
	local drawn = 1
	if held.releasedAt > 0 then
		drawn = math.clamp((now - held.releasedAt) / RELEASE, 0, 1)
		if drawn >= 1 then
			held.releasedAt = -1
		end
		--[[ Stepped, as every clip in this game is, so the release reads as
		     a snap and not a slide. ]]
		drawn = math.ceil((1 - drawn) * 3) / 3
	end
	held.drawArm.CFrame = base
		* CFrame.new(-0.5, 0.45, 0.1 + 0.45 * drawn)
		* CFrame.Angles(0, -0.3, 0)
	local stave = base * CFrame.new(0.95, 0.5, -0.5)
	held.parts[6].CFrame = stave * CFrame.new(0, 0.55, 0.1) * CFrame.Angles(0.5, 0, 0)
	held.parts[7].CFrame = stave
	held.parts[8].CFrame = stave * CFrame.new(0, -0.55, 0.1) * CFrame.Angles(-0.5, 0, 0)
	held.parts[9].CFrame = base * CFrame.new(0, -1.1, 0.1) * CFrame.Angles(0.3, 0, 0)
end

--[[ The ghost loosed its copy of the volley: the draw arm snaps and a wisp
     breaks off the bow. The server says where it stood, which is only used
     for the puff — the archer's own place is the client's, so it never
     stutters between volleys. ]]
local function onGhostVolley(at: Vector3)
	local held = ghost
	if held then
		held.releasedAt = os.clock()
	end
	SoundFx.play("fx_ghost_quiver")
	Voxel.burst(at + Vector3.new(0, 1, 0), 4, { SPIRIT, SPIRIT_DEEP }, 7, 0.4, 0.3, 4)
end

function RangerBuildFx.start()
	FxEvents.launched:connect(onLaunched)
	--[[ The ghost stands behind the aim, so it tracks the volleys this
	     client already announces to itself. ]]
	FxEvents.fired:connect(function(aim: Vector3)
		lastAim = aim
	end)
	Remotes.event(Remotes.UpgradeFx).OnClientEvent
		:Connect(function(kind: string, owner: Player, ...)
			if kind == "ArrowRain" then
				onRain(...)
			elseif kind == "GhostQuiver" and owner == Players.LocalPlayer then
				onGhostVolley(...)
			elseif kind == "Thornfall" then
				onThornfall(...)
			elseif kind == "Headhunter" and owner == Players.LocalPlayer then
				onHeadhunter(...)
			end
		end)
	RunService.Heartbeat:Connect(function()
		ghostStep()
		windStep()
	end)
end

return RangerBuildFx
