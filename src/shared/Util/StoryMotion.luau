--!strict
--[[
	What the story cutscene draws at a moment (`Config/StoryMotion`): pure, so
	`UI/StoryCutscene` draws it from one clock and `tests/StoryMotion.spec`
	pins it. A port of the approved Claude Design project's `cutscene.jsx`.

	`StoryMotion.draw` fills a `Scene` in place every frame (no tables made
	per frame): the groups on screen, each its camera, its opacity, its frames'
	opacities and its pixel overlays, then the overlays across the whole
	screen, the flash and the black. Everything is in stage pixels; overlay
	blocks are already on whole pixels.

	It draws the King's cutscene (`Config/StoryMotion`) unless it is handed
	another `Look`: each area's cutscene (`Config/AreaCutscenes`), ported
	the same way from its own Claude Design project.
]]

local Config = require(script.Parent.Parent.Config.StoryMotion)

local StoryMotion = {}

export type Rects = Config.Rects

export type Layer = {
	group: number,
	opacity: number,
	s: number,
	tx: number,
	ty: number,
	--[[ The frames showing (frame numbers) and how opaque each is. ]]
	count: number,
	frames: { number },
	alphas: { number },
	rects: Rects,
	--[[ The group's wobbling cut-outs (`Group.shift`), on the stage: each
	     box's place and size, and where the whole frame sits inside it. ]]
	cuts: number,
	cut: { Cut },
}

export type Cut = { x: number, y: number, w: number, h: number, ox: number, oy: number }

export type Scene = {
	count: number,
	layers: { Layer },
	screen: Rects,
	flash: number,
	black: number,
}

type Timed = Config.Timed

--[[ When each frame starts, from the first frame (frame numbers 1 to n),
     and when the last ends. ]]
export type Cues = { starts: { number }, black: number }

local NONE: { { number } } = {}
local DEFAULT_DISSOLVE = 0.14
local BLACK = Color3.new(0, 0, 0)
local WHITE = Color3.new(1, 1, 1)

--[[ The look `StoryMotion.draw` is drawing (set at its start, so the
     helpers below need not pass it along). ]]
local L: Config.Look = Config

local function c01(v: number): number
	return if v < 0 then 0 elseif v > 1 then 1 else v
end

local function lerp(a: number, b: number, u: number): number
	return a + (b - a) * u
end

--[[ Rises over `f` after `a` and falls over `f` before `b`. ]]
local function env(t: number, a: number, b: number, f: number): number
	return c01(math.min((t - a) / f, (b - t) / f))
end

local function round(v: number): number
	return math.floor(v + 0.5)
end

local function snapPx(v: number, g: number): number
	return round(v / g) * g
end

--[[ The same pseudo-random number for the same `i`, as the Design has it. ]]
local function rnd(i: number): number
	local x = math.sin(i * 127.1 + 311.7) * 43758.5453
	return x - math.floor(x)
end

local EASE: { [string]: (number) -> number } = {
	drift = function(u)
		return -(math.cos(math.pi * u) - 1) / 2
	end,
	snap = function(u)
		return if u == 1 then 1 else 1 - 2 ^ (-10 * u)
	end,
	glide = function(u)
		return u
	end,
}

--[[ Each sprite as runs of one colour along a row (fewer blocks to draw,
     the same picture). ]]
type Run = { col: number, row: number, len: number, colour: Color3, dim: number }
type Sheet = { cols: number, rows: number, runs: { Run } }
local sheetsFor: { [Config.Look]: { [string]: Sheet } } = {}

local function sheets(look: Config.Look): { [string]: Sheet }
	local known = sheetsFor[look]
	if known then
		return known
	end
	local out = {}
	for name, rows in look.sprites do
		local runs = {}
		for r, row in rows do
			local c = 1
			while c <= #row do
				local ch = row:sub(c, c)
				local len = 1
				while c + len <= #row and row:sub(c + len, c + len) == ch do
					len += 1
				end
				if ch ~= "." then
					table.insert(runs, {
						col = c - 1,
						row = r - 1,
						len = len,
						colour = look.palette[ch],
						dim = look.dim[ch] or 1,
					})
				end
				c += len
			end
		end
		out[name] = { cols = #rows[1], rows = #rows, runs = runs }
	end
	sheetsFor[look] = out
	return out
end

local RUNS = sheets(Config)
local LEAVES = { "leafA", "leafC", "leafB" }

local function newRects(): Rects
	return { n = 0, x = {}, y = {}, w = {}, h = {}, colour = {}, alpha = {} }
end

function StoryMotion.newScene(): Scene
	return { count = 0, layers = {}, screen = newRects(), flash = 0, black = 1 }
end

--[[ The frames' start times from their holds, in show order. ]]
function StoryMotion.cues(holds: { number }): Cues
	local starts, at = {}, 0
	for i, hold in holds do
		starts[i] = at
		at += hold
	end
	return { starts = starts, black = at }
end

local function finish(cues: Cues, n: number): number
	return if n >= #cues.starts then cues.black else cues.starts[n + 1]
end

local timedFor: { [Config.Layout]: { cues: Cues, list: { Timed } } } = {}

local function timing(layout: Config.Layout, cues: Cues): { Timed }
	local known = timedFor[layout]
	if known and known.cues == cues then
		return known.list
	end
	local list = {}
	for i, g in layout.groups do
		local dIn = g.dIn or DEFAULT_DISSOLVE
		local nextGroup = layout.groups[i + 1]
		local dOut = if nextGroup then nextGroup.dIn or DEFAULT_DISSOLVE else 0
		local gs = cues.starts[g.f[1]]
		local ge = finish(cues, g.f[#g.f])
		list[i] = { g = g, gs = gs, ge = ge, dIn = dIn, a = gs - dIn / 2, b = ge + dOut / 2 }
	end
	timedFor[layout] = { cues = cues, list = list }
	return list
end

local function noise(t: number, seed: number): number
	return math.sin(t * 47 + seed) * 0.6 + math.sin(t * 83 + seed * 2.3) * 0.4
end

local function push(
	r: Rects,
	x: number,
	y: number,
	w: number,
	h: number,
	colour: Color3,
	alpha: number
)
	local n = r.n + 1
	r.n = n
	r.x[n], r.y[n], r.w[n], r.h[n], r.colour[n], r.alpha[n] = x, y, w, h, colour, alpha
end

type Cam = Config.Cam
local SCREEN_CAM: Cam = { s = 1, tx = 0, ty = 0 }

local function sprite(
	r: Rects,
	stage: Vector2,
	name: string,
	p: number,
	x: number,
	y: number,
	scale: number,
	op: number,
	cam: Cam
)
	if op <= 0.003 then
		return
	end
	local s = RUNS[name]
	local q = math.max(1, round(p * scale * cam.s))
	local ox = round(cam.tx + x * cam.s - s.cols * q / 2)
	local oy = round(cam.ty + y * cam.s - s.rows * q / 2)
	if ox > stage.X or oy > stage.Y or ox + s.cols * q < 0 or oy + s.rows * q < 0 then
		return
	end
	for _, run in s.runs do
		push(r, ox + run.col * q, oy + run.row * q, run.len * q, q, run.colour, op * run.dim)
	end
end

local function block(
	r: Rects,
	stage: Vector2,
	x: number,
	y: number,
	w: number,
	h: number,
	colour: Color3,
	op: number
)
	if op <= 0.003 then
		return
	end
	local bx, by = round(x), round(y)
	local bw, bh = math.max(1, round(w)), math.max(1, round(h))
	if bx > stage.X or by > stage.Y or bx + bw < 0 or by + bh < 0 then
		return
	end
	push(r, bx, by, bw, bh, colour, op)
end

local function camera(layout: Config.Layout, timed: Timed, t: number, cues: Cues): Cam
	local g = timed.g
	local p = c01((t - timed.a) / (timed.b - timed.a))
	local u = EASE[g.e](p)
	local uc = EASE[g.ec or g.e](p)
	local s = lerp(g.s[1], g.s[2], u)
	if g.breath then
		s += g.breath * math.sin(math.pi * u)
	end
	local cx = lerp(g.c[1][1], g.c[2][1], uc)
	local cy = lerp(g.c[1][2], g.c[2][2], uc)
	local sway = g.sway
	if sway then
		cx += sway[1] * math.sin((if sway[3] == 1 then t - timed.a else t) * sway[2])
	end
	for _, kick in g.kicks or NONE do
		local t0 = cues.starts[kick[1]] + (kick[3] or 0)
		if t >= t0 then
			s += kick[2] * math.exp(-(t - t0) * 10)
		end
	end
	local amp = g.rumble or 0
	if g.rumbleTo then
		amp = lerp(amp, g.rumbleTo, u)
	end
	local ramp = g.ramp
	if ramp then
		amp += lerp(ramp[1], ramp[2], c01((t - timed.gs) / (timed.ge - timed.gs)))
	end
	for _, shake in g.shakes or NONE do
		local t0 = cues.starts[shake[1]]
		if t >= t0 then
			amp += shake[2] * math.exp(-(t - t0) * shake[3])
		end
	end
	s *= layout.base
	local shx = snapPx(amp * noise(t, 1.7), 2)
	local shy = snapPx(amp * noise(t, 5.1) * 0.7, 2)
	local stage = layout.stage
	local tx = math.min(0, math.max(stage.X - L.image.X * s, stage.X / 2 - cx * s + shx))
	local ty = math.min(0, math.max(stage.Y - L.image.Y * s, stage.Y / 2 - cy * s + shy))
	return { s = s, tx = tx, ty = ty }
end

local function ring(
	r: Rects,
	stage: Vector2,
	cx: number,
	cy: number,
	radius: number,
	sy: number,
	op: number,
	cam: Cam,
	colour: Color3?
)
	local n = math.max(24, math.min(120, round(2 * math.pi * radius / 18)))
	local b = round((8 + radius * 0.012) / 2) * 2
	local size = math.max(1, round(b * cam.s))
	for j = 0, n - 1 do
		local th = (j / n) * math.pi * 2
		local x = cx + math.cos(th) * radius
		local y = cy + math.sin(th) * radius * sy
		if x < -20 or x > L.image.X + 20 or y < -20 or y > L.image.Y + 20 then
			continue
		end
		block(
			r,
			stage,
			cam.tx + snapPx(x - b / 2, 4) * cam.s,
			cam.ty + snapPx(y - b / 2, 4) * cam.s,
			size,
			size,
			colour or L.ringColour,
			op
		)
	end
end

--[[ A block placed in frame pixels (on a 4 px grid), moved and scaled
     with the camera. ]]
local function worldBlock(
	r: Rects,
	stage: Vector2,
	cam: Cam,
	x: number,
	y: number,
	w: number,
	h: number,
	colour: Color3,
	op: number
)
	block(
		r,
		stage,
		cam.tx + snapPx(x, 4) * cam.s,
		cam.ty + snapPx(y, 4) * cam.s,
		math.max(1, round(w * cam.s)),
		math.max(1, round(h * cam.s)),
		colour,
		op
	)
end

--[[ A square outline `th` thick. ]]
local function hollow(
	r: Rects,
	stage: Vector2,
	cam: Cam,
	x: number,
	y: number,
	w: number,
	h: number,
	th: number,
	colour: Color3,
	op: number
)
	worldBlock(r, stage, cam, x, y, w, th, colour, op)
	worldBlock(r, stage, cam, x, y + h - th, w, th, colour, op)
	worldBlock(r, stage, cam, x, y + th, th, h - 2 * th, colour, op)
	worldBlock(r, stage, cam, x + w - th, y + th, th, h - 2 * th, colour, op)
end

--[[ Two glowing outlines round an eye `size` across. ]]
local function glowEye(
	r: Rects,
	stage: Vector2,
	cam: Cam,
	x: number,
	y: number,
	size: number,
	op: number
)
	local colour = L.glowColour or Color3.fromRGB(255, 42, 58)
	local h = size / 2
	local th = if size > 30 then 8 else 4
	hollow(
		r,
		stage,
		cam,
		x - h - th,
		y - h - th,
		size + 2 * th,
		size + 2 * th,
		th,
		colour,
		op * 0.85
	)
	hollow(
		r,
		stage,
		cam,
		x - h - 2 * th,
		y - h - 2 * th,
		size + 4 * th,
		size + 4 * th,
		th,
		colour,
		op * 0.4
	)
end

--[[ How strongly an area's own overlay shows now: the most of the groups
     whose `fx[key]` is set (true is 1). ]]
local function fxWindow(list: { Timed }, t: number, key: string, fade: number): number
	local e = 0
	for _, timed in list do
		local fx = timed.g.fx
		local v = fx and fx[key]
		if v then
			local strength = if v == true then 1 else v :: number
			e = math.max(e, env(t, timed.gs - 0.05, timed.ge + 0.05, fade) * strength)
		end
	end
	return e
end

--[[ What an area's own overlays draw with (`Config.Pen`). ]]
local PEN: Config.Pen = table.freeze({
	sprite = sprite,
	block = block,
	ring = ring,
	worldBlock = worldBlock,
	hollow = hollow,
	window = fxWindow,
	env = env,
	rnd = rnd,
	c01 = c01,
	lerp = lerp,
	snapPx = snapPx,
	screen = SCREEN_CAM,
})

--[[ The area cutscenes' overlays that move with a group's camera, under
     the King's ones (the order the Designs draw them in). ]]
local function areaFx(
	r: Rects,
	layout: Config.Layout,
	timed: Timed,
	t: number,
	cues: Cues,
	cam: Cam
)
	local g = timed.g
	local stage = layout.stage
	local darken = g.darken
	if darken then
		local u = c01((t - timed.a) / (timed.b - timed.a))
		block(r, stage, 0, 0, stage.X, stage.Y, BLACK, lerp(darken[1], darken[2], u))
	end
	local glow = g.glow
	if glow then
		for _, spot in glow do
			local t0 = cues.starts[spot[1]]
			if t < t0 then
				continue
			end
			local a = t - t0
			local p = if g.glowStyle == "glare"
				then 0.6 + 0.4 * math.sin(a * 9) * (0.5 + 0.5 * math.exp(-a))
				else 0.55 + 0.45 * math.sin(a * 14) * math.exp(-a * 1.2) + 0.2 * math.sin(
					t * 6
				)
			glowEye(r, stage, cam, spot[2], spot[3], spot[4], c01(p))
		end
	end
	local twang = g.twang
	if twang then
		local a = t - cues.starts[twang[1]]
		local k = math.exp(-a * 1.8)
		if a >= 0 and k >= 0.04 then
			local on = math.floor(a * 24) % 2 == 0
			local colour = L.lineColour or WHITE
			for _, side in { -1, 1 } do
				for i = 0, 2 do
					local x = twang[2] + side * (190 + i * 40 + (if on then 0 else 8))
					local op = k * (1 - i * 0.25)
					for row = 0, 6 do
						local d = math.abs(row - 3)
						worldBlock(
							r,
							stage,
							cam,
							x - side * d * d * 2,
							twang[3] + row * 12 + (if on then 0 else 6),
							8,
							12,
							colour,
							op
						)
					end
				end
			end
		end
	end
	local pulse = g.pulse
	if pulse then
		local u = c01((t - timed.gs) / (timed.ge - timed.gs))
		local x = lerp(0, L.image.X, u ^ 0.9)
		local head = L.pulseHead or WHITE
		local tail = L.pulseColour or WHITE
		for i = 0, 7 do
			worldBlock(
				r,
				stage,
				cam,
				x - i * 24,
				pulse - (if i == 0 then 4 else 0),
				16,
				if i == 0 then 16 else 8,
				if i < 2 then head else tail,
				(1 - i / 8) * 0.9
			)
		end
	end
	if L.worldFx and g.fx then
		L.worldFx(PEN, r, stage, timed, t, cues.starts, cam)
	end
end

--[[ Where the group's wobbling cut-outs sit now (`Group.shift`): each box
     where the camera puts it, the frame inside it slid along the axis. ]]
local function cuts(layer: Layer, g: Config.Group, t: number, cam: Cam)
	layer.cuts = 0
	local shift = g.shift
	if not shift then
		return
	end
	for k, box in shift.boxes do
		local d = round(math.sin(t * shift.freq + (k - 1) * 1.7) * shift.amp)
		local dx = if shift.axis == "x" then d else 0
		local dy = if shift.axis == "y" then d else 0
		local n = layer.cuts + 1
		layer.cuts = n
		local cut = layer.cut[n]
		if not cut then
			cut = { x = 0, y = 0, w = 0, h = 0, ox = 0, oy = 0 }
			layer.cut[n] = cut
		end
		cut.x = cam.tx + box[1] * cam.s
		cut.y = cam.ty + box[2] * cam.s
		cut.w = box[3] * cam.s
		cut.h = box[4] * cam.s
		cut.ox = (dx - box[1]) * cam.s
		cut.oy = (dy - box[2]) * cam.s
	end
end

--[[ The overlays that move with a group's camera. ]]
local function groupFx(
	r: Rects,
	layout: Config.Layout,
	timed: Timed,
	t: number,
	cues: Cues,
	cam: Cam
)
	local g = timed.g
	local stage = layout.stage
	areaFx(r, layout, timed, t, cues, cam)
	local steam = g.steam
	if steam then
		local e = env(t, timed.gs - 0.1, timed.ge, 0.25)
		if e > 0 then
			local big = if g.bigSteamAt and t >= cues.starts[g.bigSteamAt] then 1.5 else 1
			local life, count = 0.9, 6
			for k, vent in steam do
				for i = 0, count - 1 do
					local age = (((t - timed.gs) + i * life / count) % life + life) % life
					local q = age / life
					sprite(
						r,
						stage,
						"puff",
						5,
						vent[1] + vent[3] * (30 + q * 120),
						vent[2] - q * 90 - rnd(i + (k - 1) * 9) * 10,
						(0.8 + q * 2.4) * big,
						e * (1 - q) * 0.9,
						cam
					)
				end
			end
		end
	end
	local roar = g.roar
	if roar then
		-- a second, smaller burst on the group's second frame, if it has one
		local bursts = { { cues.starts[g.f[1]], 26, 1 } }
		if g.f[2] then
			table.insert(bursts, { cues.starts[g.f[2]], 14, 0.7 })
		end
		for bi, burst in bursts do
			local a = t - burst[1]
			if a < 0 or a > 1.6 then
				continue
			end
			local seed = (bi - 1) * 50
			for i = 0, burst[2] - 1 do
				local th = rnd(i * 3 + seed) * math.pi * 2
				local v = (350 + rnd(i * 7 + seed) * 550) * burst[3]
				sprite(
					r,
					stage,
					L.roarSprite or "drop",
					6,
					roar[1] + math.cos(th) * v * a,
					roar[2] + math.sin(th) * v * a + 450 * a * a,
					1 + rnd(i + 11) * 0.8,
					c01(1.4 - a),
					cam
				)
			end
		end
		for k = 0, 5 do
			local a = t - (timed.gs + k * 0.3)
			if a >= 0 and a <= 1.2 then
				ring(r, stage, roar[1], roar[2], 60 + 1000 * a ^ 0.8, 1, (1 - a / 1.2) * 0.75, cam)
			end
		end
	end
	if g.wave then
		for k = 0, 4 do
			local a = t - (timed.gs - 0.2 + k * 0.45)
			if a >= 0 and a <= 1.6 then
				ring(r, stage, -150, 380, 300 + 800 * a, 0.7, (1 - a / 1.6) * 0.7, cam)
			end
		end
	end
	local rustle = g.rustle
	if rustle then
		local t0 = cues.starts[8]
		for i = 0, 6 do
			local a = t - t0 - i * 0.06
			if a < 0 or a > 1.4 then
				continue
			end
			local vx = (rnd(i + 3) - 0.5) * 360
			local vy = -220 - rnd(i + 8) * 160
			sprite(
				r,
				stage,
				LEAVES[math.floor(t * 8 + i) % 3 + 1],
				6,
				rustle[1] + vx * a + math.sin(a * 6 + i) * 20,
				rustle[2] + vy * a + 260 * a * a,
				1,
				c01((1.4 - a) * 2),
				cam
			)
		end
	end
	if g.sparkle then
		for i, at in L.sparks do
			local w = math.max(0, math.sin(t * 5 + (i - 1) * 1.9))
			sprite(
				r,
				stage,
				"spark",
				5,
				at[1],
				at[2],
				0.6 + w * 0.6,
				w * env(t, timed.gs - 0.1, timed.ge, 0.2),
				cam
			)
		end
	end
end

--[[ How strongly an overlay that belongs to some groups shows now. ]]
local function windowEnv(list: { Timed }, t: number, key: string, fade: number): number
	local e = 0
	for _, timed in list do
		local v = (timed.g :: any)[key]
		if v then
			local strength = if v == true then 1 else v :: number
			e = math.max(e, env(t, timed.gs - 0.05, timed.ge + 0.05, fade) * strength)
		end
	end
	return e
end

--[[ The overlays across the whole screen. ]]
local function screenFx(r: Rects, layout: Config.Layout, list: { Timed }, t: number)
	local stage = layout.stage
	if L.screenFx then
		L.screenFx(PEN, r, stage, list, t)
	end
	local ff = windowEnv(list, t, "ff", 0.3)
	if ff > 0 then
		local spec = layout.fireflies
		for i = 0, spec.count - 1 do
			local x = spec.x + rnd(i) * spec.w + math.sin(t * 0.5 + i * 2.1) * 34
			local y = 60
				+ rnd(i + 40) * spec.h
				+ math.sin(t * 0.7 + i * 1.3) * 22
				- ((t * 8 + i * 30) % 60)
			local twinkle = (0.5 + 0.5 * math.sin(t * 3 + i * 4.7)) ^ 2
			sprite(r, stage, "fly", 4, x, y, 1, ff * (0.25 + twinkle * 0.75), SCREEN_CAM)
		end
	end
	local motes = windowEnv(list, t, "motes", 0.3)
	local moteSpan = layout.motes
	if motes > 0 and moteSpan then
		for i = 0, 21 do
			local u = (t * (0.04 + rnd(i + 500) * 0.05) + rnd(i + 510)) % 1
			sprite(
				r,
				stage,
				"mote",
				4,
				moteSpan[1] + rnd(i + 520) * moteSpan[2] + math.sin(t * 0.8 + i) * 30,
				-20 + u * (stage.Y + 40),
				1,
				motes * 0.8,
				SCREEN_CAM
			)
		end
	end
	local vig = windowEnv(list, t, "vig", 0.4)
	if vig > 0 then
		local th = 28
		for i = 0, 4 do
			local o = i * th
			local op = vig * (5 - i) * 0.1
			block(r, stage, o, o, stage.X - 2 * o, th, BLACK, op)
			block(r, stage, o, stage.Y - o - th, stage.X - 2 * o, th, BLACK, op)
			block(r, stage, o, o + th, th, stage.Y - 2 * o - 2 * th, BLACK, op)
			block(r, stage, stage.X - o - th, o + th, th, stage.Y - 2 * o - 2 * th, BLACK, op)
		end
	end
	local strands = layout.webs
	if strands then
		local colour = L.webColour or WHITE
		for _, timed in list do
			if not timed.g.webs or t < timed.a or t >= timed.b then
				continue
			end
			for i, s in strands do
				local u = c01((t - timed.gs - 0.1 - (i - 1) * 0.12) / 0.5)
				if u <= 0 then
					continue
				end
				local n = round(math.sqrt((s[3] - s[1]) ^ 2 + (s[4] - s[2]) ^ 2) / 4)
				for k = 0, math.floor(n * u) do
					local q = k / n
					block(
						r,
						stage,
						snapPx(lerp(s[1], s[3], q), 4),
						snapPx(lerp(s[2], s[4], q), 4),
						4,
						4,
						colour,
						0.95
					)
				end
			end
		end
	end
	local wind = windowEnv(list, t, "wind", 0.15)
	if wind > 0 then
		local n = round(26 * wind)
		local op = math.min(1, wind * 2)
		for i = 0, n - 1 do
			local speed = 0.55 + rnd(i + 70) * 0.6
			local u = (t * speed + rnd(i + 90)) % 1
			local x = -80 + u * (stage.X + 160)
			local y = 40 + rnd(i + 110) * (stage.Y - 100) + math.sin(t * 4 + i) * 30 - u * 80
			sprite(
				r,
				stage,
				LEAVES[math.floor(t * 9 + i) % 3 + 1],
				5 + (i % 3),
				x,
				y,
				1,
				op,
				SCREEN_CAM
			)
		end
	end
	local fall = windowEnv(list, t, "fall", 0.3)
	if fall > 0 then
		local fx = layout.fallX
		for i = 0, 4 do
			local u = (t * 0.18 + rnd(i + 200)) % 1
			sprite(
				r,
				stage,
				LEAVES[math.floor(t * 3 + i) % 3 + 1],
				5,
				fx[1] + rnd(i + 220) * fx[2] + math.sin(t * 1.5 + i) * 40,
				-40 + u * (stage.Y + 80),
				1,
				fall,
				SCREEN_CAM
			)
		end
	end
	local speed = windowEnv(list, t, "speed", 0.08)
	if speed > 0 then
		local spec = layout.speed
		for i = 0, 13 do
			local len = 80 + rnd(i + 300) * 160
			local run = (t * 1600 + rnd(i + 310) * spec.span) % spec.span
			local x = spec.x + (if spec.back then spec.span - run else run)
			-- each line fades in from where it starts
			local from = if spec.back then spec.x + spec.span - x else x - spec.x
			local y = snapPx(spec.y + rnd(i + 320) * spec.h, 4)
			block(
				r,
				stage,
				snapPx(x, 4),
				y,
				snapPx(len, 4),
				if i % 3 == 0 then 6 else 4,
				Color3.new(1, 1, 1),
				speed * 0.6 * c01(from / spec.fade)
			)
		end
	end
	local zoom = windowEnv(list, t, "zoomLines", 0.2)
	if zoom > 0 then
		local from = layout.zoomFrom
		for i = 0, 19 do
			local th = rnd(i + 400) * math.pi * 2
			if th > math.pi * 0.3 and th < math.pi * 0.7 then
				th += math.pi * 0.9
			end
			local radius = 260 + ((t * 900 + rnd(i + 410) * 600) % 600)
			local len = 60 + rnd(i + 420) * 90
			local op = zoom * 0.5 * c01((radius - 260) / 120)
			if op <= 0.003 then
				continue
			end
			local sx, sy = from.X + math.cos(th) * radius, from.Y + math.sin(th) * radius
			local lx, ly = math.huge, math.huge
			for k = 0, len, 2 do
				local gx = math.floor((sx + math.cos(th) * k) / 4) * 4
				local gy = math.floor((sy + math.sin(th) * k + 2) / 4) * 4
				if gx ~= lx or gy ~= ly then
					lx, ly = gx, gy
					block(r, stage, gx, gy, 4, 4, Color3.new(1, 1, 1), op)
				end
			end
		end
	end
end

--[[ Fills `scene` for `t` seconds after the first frame. `ready(n)` says
     whether frame `n` can draw: one that cannot is left out, and the frame
     before it stays up instead (in its own group, or the group before).
     `look` is the cutscene `layout` belongs to (the King's when nil). ]]
function StoryMotion.draw(
	scene: Scene,
	layout: Config.Layout,
	cues: Cues,
	t: number,
	ready: (number) -> boolean,
	look: Config.Look?
)
	L = look or Config
	RUNS = sheets(L)
	local list = timing(layout, cues)
	scene.count = 0
	scene.screen.n = 0
	scene.flash = 0
	for i, timed in list do
		local g = timed.g
		if g.flash then
			local t0 = cues.starts[g.flash]
			if t >= t0 then
				scene.flash = math.max(scene.flash, c01(1 - (t - t0) / L.flashFor) * L.flashPeak)
			end
		end
		for _, flash in g.flashes or NONE do
			local a = t - cues.starts[flash[1]] - flash[2]
			if a >= 0 then
				scene.flash = math.max(scene.flash, c01(1 - a / flash[4]) * flash[3])
			end
		end
		local nextTimed = list[i + 1]
		local held = nextTimed ~= nil and not ready(nextTimed.g.f[1])
		if t < timed.a or (t >= timed.b and not held) then
			continue
		end
		local index = scene.count + 1
		local layer = scene.layers[index]
		if not layer then
			layer = {
				group = 0,
				opacity = 0,
				s = 1,
				tx = 0,
				ty = 0,
				count = 0,
				frames = {},
				alphas = {},
				rects = newRects(),
				cuts = 0,
				cut = {},
			}
			scene.layers[index] = layer
		end
		scene.count = index
		local cam = camera(layout, timed, t, cues)
		layer.group = i
		layer.opacity = if timed.dIn > 0
			then c01((t - timed.a) / timed.dIn)
			elseif t >= timed.gs then 1
			else 0
		layer.s, layer.tx, layer.ty = cam.s, cam.tx, cam.ty
		layer.count = 0
		local pair = g.dPair or 0.3
		for j, n in g.f do
			if not ready(n) then
				continue
			end
			local fs = cues.starts[n]
			local last = j == #g.f
			local nextReady = not last and ready(g.f[j + 1])
			local fa = if j == 1 then -math.huge else fs - pair / 2
			local fb = if last or not nextReady then math.huge else finish(cues, n) + pair / 2
			if t >= fa and t < fb then
				layer.count += 1
				layer.frames[layer.count] = n
				layer.alphas[layer.count] = if j == 1 then 1 else c01((t - fa) / pair)
			end
		end
		layer.rects.n = 0
		groupFx(layer.rects, layout, timed, t, cues, cam)
		if g.shift and ready(g.shift.frame) then
			cuts(layer, g, t, cam)
		else
			layer.cuts = 0
		end
	end
	screenFx(scene.screen, layout, list, t)
	scene.black = math.max(c01(1 - t / L.fadeIn), c01((t - (cues.black - L.fadeOut)) / L.fadeOut))
end

return StoryMotion
