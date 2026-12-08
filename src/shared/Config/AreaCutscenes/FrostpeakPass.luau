--!strict
--[[
	Frostpeak Pass's cutscene, "The Sneeze" (owner, 2026-12-03): the heroes
	trudge up the pass in a blizzard, the Ranger's nose twitches, builds,
	and: ACHOO! The echo rolls up the mountain to a huge snow mound, which
	opens two angry eyes, shakes off the snow and stands: Rimeheart, his
	frozen heart glowing. He beats his chest and roars, the mountain
	cracks, the others glare at the Ranger, they run from the avalanche
	into an ice cave, and it buries the mouth, Rimeheart roaring on top.

	Every picture is a Codex frame drawn from the owner's approved
	storyboard (`assets/concepts/blocky/ui/story/areas.py`, frames p01 to
	p13), cut and uploaded as Thornwood's were. How it moves is ported
	number for number from the Claude Design project "The Sneeze (Frostpeak
	Pass cutscene)" (`cutscene-frostpeak.jsx`): its camera in the groups,
	its own overlays in `worldFx` and `screenFx` below.
]]

local StoryMotion = require(script.Parent.Parent.StoryMotion)
local StoryReframe = require(script.Parent.Parent.Parent.Util.StoryReframe)
local StoryTimeline = require(script.Parent.Parent.Parent.Util.StoryTimeline)

local WHITE = Color3.fromRGB(255, 255, 255)
local EYES = Color3.fromRGB(127, 220, 255)
local HEART = Color3.fromRGB(191, 234, 255)
local ECHO = Color3.fromRGB(191, 230, 255)

local FROST = { "puff", "flake", "puff" }
local CHUNKS = { "chunk", "flake", "chunk" }
local SPRAY = { "flake", "chunk", "puff" }

--[[ `fx`: `blow` driven snow and `fall` drifting snow across the screen
     (by strength); `frost` the sneeze's puff {x, y, frame}; `echo` rings
     rolling up the slope; `eyesGlow` and `heart` icy outlines; `chunks`
     snow shaken off at a frame; `roar` a burst and rings from a point, on
     the group's last frame; `spray` snow thrown up at a frame; `runSpray`
     snow kicked up along the bottom of the screen; `pour` the avalanche
     past the cave mouth from a frame. ]]
local LANDSCAPE: { StoryMotion.Group } = {
	{
		f = { 1 },
		s = { 1.0, 1.12 },
		c = { { 640, 380 }, { 610, 360 } },
		e = "drift",
		dIn = 0,
		fx = { blow = 1 },
	},
	{
		f = { 2, 3 },
		s = { 1.04, 1.2 },
		c = { { 640, 370 }, { 690, 400 } },
		e = "drift",
		dPair = 0.4,
		ramp = { 0.5, 5 },
	},
	{
		f = { 4 },
		s = { 1.1, 1.14 },
		c = { { 640, 360 }, { 660, 350 } },
		e = "drift",
		dIn = 0.04,
		kicks = { { 4, 0.12 } },
		shakes = { { 4, 12, 2.5 } },
		fx = { frost = { 720, 335, 4 } },
	},
	{
		f = { 5 },
		s = { 1.2, 1.2 },
		c = { { 400, 520 }, { 820, 200 } },
		e = "drift",
		fx = { echo = true },
	},
	{
		f = { 6 },
		s = { 1.06, 1.1 },
		c = { { 640, 380 }, { 640, 360 } },
		e = "drift",
		rumble = 1.5,
		dIn = 0.2,
	},
	{
		f = { 7 },
		s = { 1.05, 1.1 },
		c = { { 640, 370 }, { 640, 370 } },
		e = "snap",
		dIn = 0.04,
		kicks = { { 7, 0.1 } },
		shakes = { { 7, 8, 3 } },
		fx = { eyesGlow = 7 },
	},
	{
		f = { 8, 9 },
		s = { 1.04, 1.1 },
		c = { { 640, 360 }, { 640, 320 } },
		e = "drift",
		dIn = 0.04,
		dPair = 0.04,
		kicks = { { 9, 0.06 } },
		shakes = { { 8, 9, 3 }, { 9, 6, 3 } },
		fx = { chunks = 8, heart = 9 },
	},
	{
		f = { 10, 11 },
		s = { 1.04, 1.1 },
		c = { { 640, 380 }, { 640, 340 } },
		e = "drift",
		dPair = 0.04,
		-- two beats of his chest, then the roar
		kicks = { { 10, 0.05 }, { 10, 0.05, 0.5 }, { 11, 0.1 } },
		shakes = { { 11, 14, 2.2 } },
		flash = 11,
		fx = { roar = { 640, 270 } },
	},
	{
		f = { 12, 13 },
		s = { 1.04, 1.12 },
		c = { { 640, 360 }, { 640, 340 } },
		e = "drift",
		dPair = 0.04,
		ramp = { 0.5, 4 },
		kicks = { { 13, 0.06 } },
		shakes = { { 13, 14, 2 } },
		fx = { spray = 13 },
	},
	-- the glare: dead still
	{ f = { 14 }, s = { 1.0, 1.0 }, c = { { 640, 360 }, { 640, 360 } }, e = "glide" },
	{
		f = { 15, 16 },
		s = { 1.06, 1.12 },
		c = { { 640, 360 }, { 640, 360 } },
		e = "drift",
		dPair = 0.04,
		rumble = 2.5,
		speed = true,
		fx = { runSpray = true },
	},
	{
		f = { 17, 18 },
		s = { 1.06, 1.14 },
		c = { { 640, 360 }, { 760, 340 } },
		e = "snap",
		dIn = 0.04,
		dPair = 0.08,
		shakes = { { 18, 13, 2.2 } },
		fx = { pour = 18 },
	},
	{
		f = { 19 },
		s = { 1.25, 1.0 },
		c = { { 640, 260 }, { 640, 360 } },
		e = "drift",
		fx = { roar = { 668, 152 }, fall = 1 },
	},
}

--[[ The tall screen's own camera, by group: a tall screen shows a strip
     of each frame about 405 px wide, so a shot's subject is centred, a
     wide shot is panned across, and the pushes are gentler. ]]
local PORTRAIT: { [number]: { [string]: any } } = {
	[1] = { s = { 1.0, 1.0 }, c = { { 300, 380 }, { 860, 360 } } },
	[2] = { s = { 1.0, 1.1 }, c = { { 650, 370 }, { 660, 390 } } },
	[3] = { s = { 1.0, 1.04 }, c = { { 620, 360 }, { 760, 340 } } },
	[4] = { s = { 1.3, 1.3 }, c = { { 330, 440 }, { 820, 280 } } },
	[5] = { s = { 1.0, 1.06 }, c = { { 480, 380 }, { 780, 360 } } },
	[6] = { s = { 1.0, 1.04 }, c = { { 580, 370 }, { 860, 370 } }, ec = "drift" },
	[7] = { s = { 1.0, 1.06 }, c = { { 680, 360 }, { 670, 320 } } },
	[8] = { s = { 1.0, 1.06 } },
	[9] = { s = { 1.0, 1.08 }, c = { { 640, 340 }, { 760, 380 } } },
	[10] = { c = { { 340, 360 }, { 940, 360 } } },
	[11] = { s = { 1.0, 1.04 }, c = { { 320, 360 }, { 960, 360 } } },
	[12] = { s = { 1.0, 1.06 }, c = { { 480, 380 }, { 1000, 360 } }, ec = "glide" },
	[13] = { s = { 1.2, 1.0 }, c = { { 650, 280 }, { 650, 360 } } },
}

--[[ `n` sprites thrown from a point at `t0`, between two angles and two
     speeds, pulled down by `gravity`. ]]
local function burst(
	pen: StoryMotion.Pen,
	r: StoryMotion.Rects,
	stage: Vector2,
	cam: StoryMotion.Cam,
	t: number,
	cx: number,
	cy: number,
	t0: number,
	n: number,
	v0: number,
	v1: number,
	names: { string },
	th0: number,
	th1: number,
	gravity: number
)
	local a = t - t0
	if a < 0 or a > 1.5 then
		return
	end
	for i = 0, n - 1 do
		local th = pen.lerp(th0, th1, pen.rnd(i * 3 + 7))
		local v = pen.lerp(v0, v1, pen.rnd(i * 7 + 13))
		pen.sprite(
			r,
			stage,
			names[i % #names + 1],
			6,
			cx + math.cos(th) * v * a,
			cy + math.sin(th) * v * a + gravity * a * a,
			0.8 + pen.rnd(i + 11) * 0.9,
			pen.c01(1.5 - a),
			cam
		)
	end
end

--[[ Two icy outlines round a box. ]]
local function glowBox(
	pen: StoryMotion.Pen,
	r: StoryMotion.Rects,
	stage: Vector2,
	cam: StoryMotion.Cam,
	cx: number,
	cy: number,
	w: number,
	h: number,
	op: number,
	colour: Color3
)
	pen.hollow(r, stage, cam, cx - w / 2 - 8, cy - h / 2 - 8, w + 16, h + 16, 8, colour, op * 0.85)
	pen.hollow(r, stage, cam, cx - w / 2 - 16, cy - h / 2 - 16, w + 32, h + 32, 8, colour, op * 0.4)
end

local function worldFx(
	pen: StoryMotion.Pen,
	r: StoryMotion.Rects,
	stage: Vector2,
	timed: StoryMotion.Timed,
	t: number,
	starts: { number },
	cam: StoryMotion.Cam
)
	local g = timed.g
	local fx = g.fx :: { [string]: any }
	local gs, ge = timed.gs, timed.ge
	local rnd = pen.rnd
	local turn = math.pi * 2
	if fx.eyesGlow and t >= starts[fx.eyesGlow] then
		local a = t - starts[fx.eyesGlow]
		local p =
			pen.c01(0.6 + 0.4 * math.sin(a * 14) * math.exp(-a * 1.2) + 0.15 * math.sin(t * 6))
		glowBox(pen, r, stage, cam, 605, 375, 100, 56, p, EYES)
		glowBox(pen, r, stage, cam, 932, 382, 100, 56, p, EYES)
	end
	if fx.heart and t >= starts[fx.heart] then
		local a = t - starts[fx.heart]
		glowBox(
			pen,
			r,
			stage,
			cam,
			715,
			285,
			130,
			100,
			pen.c01(0.65 + 0.35 * math.sin(a * 8)),
			HEART
		)
	end
	if fx.echo then
		for k = 0, 4 do
			local a = t - (gs + k * 0.3)
			if a >= 0 and a <= 1.4 then
				local u = a / 1.4
				pen.ring(
					r,
					stage,
					pen.lerp(200, 900, u),
					pen.lerp(540, 120, u),
					70 + 90 * u,
					1,
					(1 - u) * 0.8,
					cam,
					ECHO
				)
			end
		end
	end
	local frost = fx.frost
	if frost then
		burst(
			pen,
			r,
			stage,
			cam,
			t,
			frost[1],
			frost[2],
			starts[frost[3]],
			20,
			250,
			650,
			FROST,
			-0.6,
			0.6,
			80
		)
	end
	if fx.chunks then
		burst(
			pen,
			r,
			stage,
			cam,
			t,
			640,
			420,
			starts[fx.chunks],
			22,
			300,
			800,
			CHUNKS,
			0,
			turn,
			500
		)
	end
	if fx.spray then
		burst(
			pen,
			r,
			stage,
			cam,
			t,
			640,
			700,
			starts[fx.spray],
			36,
			400,
			900,
			SPRAY,
			-math.pi * 0.9,
			-math.pi * 0.1,
			700
		)
	end
	if fx.pour and t >= starts[fx.pour] then
		local e = pen.env(t, starts[fx.pour], ge, 0.2)
		for i = 0, 31 do
			local u = (t * 1.8 + rnd(i + 600)) % 1
			pen.sprite(
				r,
				stage,
				if i % 4 == 0 then "chunk" else "flake",
				5,
				840 + rnd(i + 610) * 280,
				110 + u * 440,
				1 + rnd(i + 620),
				e * (1 - u * 0.3),
				cam
			)
		end
	end
	local roar = fx.roar
	if roar then
		local t0 = starts[g.f[#g.f]]
		burst(pen, r, stage, cam, t, roar[1], roar[2], t0, 22, 350, 800, FROST, 0, turn, 400)
		for k = 0, 5 do
			local a = t - (t0 + k * 0.3)
			if a >= 0 and a <= 1.2 then
				pen.ring(
					r,
					stage,
					roar[1],
					roar[2],
					60 + 1000 * a ^ 0.8,
					1,
					(1 - a / 1.2) * 0.75,
					cam
				)
			end
		end
	end
end

--[[ Snow across the screen: `dx` px a second leftwards, `dy` down. ]]
local function snow(
	pen: StoryMotion.Pen,
	r: StoryMotion.Rects,
	stage: Vector2,
	e: number,
	t: number,
	dx: number,
	dy: number,
	n: number,
	seed: number
)
	if e <= 0 then
		return
	end
	local span = stage.X + 300
	for i = 0, n - 1 do
		local k = 0.6 + pen.rnd(i + seed) * 0.8
		local x = (pen.rnd(i + seed + 50) * span - t * dx * k) % span - 150
		local y = (pen.rnd(i + seed + 90) * stage.Y + t * dy * k) % stage.Y
		pen.block(
			r,
			stage,
			pen.snapPx(x, 4),
			pen.snapPx(y, 4),
			if dx > 200 then 12 else 4,
			4,
			WHITE,
			e * 0.9
		)
	end
end

local function screenFx(
	pen: StoryMotion.Pen,
	r: StoryMotion.Rects,
	stage: Vector2,
	list: { StoryMotion.Timed },
	t: number
)
	local rnd = pen.rnd
	snow(pen, r, stage, pen.window(list, t, "blow", 0.2), t, 900, 220, 70, 1)
	snow(pen, r, stage, pen.window(list, t, "fall", 0.3), t, -20, 110, 40, 300)
	local spray = pen.window(list, t, "runSpray", 0.15)
	if spray > 0 then
		local kx = stage.X / 1280
		for i = 0, 19 do
			local u = (t * 1.5 + rnd(i + 700)) % 1
			pen.sprite(
				r,
				stage,
				if i % 3 == 0 then "puff" else "flake",
				5,
				(60 + rnd(i + 710) * 1160 - u * 120) * kx,
				stage.Y - 20 - math.sin(u * math.pi) * (160 + rnd(i + 720) * 200),
				0.8 + rnd(i + 730),
				spray * (1 - u * 0.5),
				pen.screen
			)
		end
	end
end

local look: StoryMotion.Look = {
	image = Vector2.new(1280, 720),
	landscape = {
		stage = Vector2.new(1280, 720),
		base = 1,
		groups = LANDSCAPE,
		fireflies = { count = 0, x = 0, w = 0, h = 0 },
		fallX = { 0, 0 },
		speed = { x = 480, span = 900, y = 170, h = 400, fade = 120, back = true },
		zoomFrom = Vector2.new(640, 300),
	},
	--[[ The tall screen: the landscape groups under `PORTRAIT`'s
	     camera, the snow spread across a tall screen. ]]
	portrait = {
		stage = Vector2.new(720, 1280),
		base = 1280 / 720,
		groups = StoryReframe(LANDSCAPE, PORTRAIT),
		fireflies = { count = 0, x = 0, w = 0, h = 0 },
		fallX = { 0, 0 },
		speed = { x = 380, span = 460, y = 380, h = 520, fade = 100, back = true },
		zoomFrom = Vector2.new(360, 560),
	},
	fadeIn = 0.5,
	fadeOut = 0.25,
	flashFor = 0.18,
	flashPeak = 0.45,
	flashColour = Color3.fromRGB(240, 248, 255),
	ringColour = Color3.fromRGB(232, 246, 255),
	palette = {
		o = Color3.fromRGB(27, 42, 92),
		w = WHITE,
		g = Color3.fromRGB(219, 232, 255),
		s = Color3.fromRGB(157, 184, 232),
		b = Color3.fromRGB(188, 208, 240),
	},
	dim = {},
	sprites = {
		puff = {
			"..ssss..",
			".swwwws.",
			"swwwwwws",
			"swwwwgws",
			"swwwgggs",
			".sggggs.",
			"..ssss..",
		},
		chunk = { ".oooo.", "owwwwo", "owwbbo", "obbbbo", ".oooo." },
		flake = { ".w.", "www", ".w." },
	},
	sparks = {},
	worldFx = worldFx,
	screenFx = screenFx,
}

local shots: { StoryTimeline.Shot } = {
	{ name = "Blizzard", frames = { { picture = "p01", hold = 2.4 } } },
	{
		name = "Nose",
		frames = {
			{ picture = "p02a", hold = 0.9 },
			{ picture = "p02b", hold = 1.1 },
		},
	},
	{ name = "Achoo", frames = { { picture = "p03", hold = 1.0 } } },
	{ name = "Echo", frames = { { picture = "p04", hold = 1.8 } } },
	{ name = "Mound", frames = { { picture = "p05", hold = 1.6 } } },
	{ name = "Eyes", frames = { { picture = "p06", hold = 1.2 } } },
	{
		name = "Stand",
		frames = {
			{ picture = "p07a", hold = 1.0 },
			{ picture = "p07b", hold = 1.4 },
		},
	},
	{
		name = "Roar",
		frames = {
			{ picture = "p08a", hold = 1.0 },
			{ picture = "p08b", hold = 1.6 },
		},
	},
	{
		name = "Avalanche",
		frames = {
			{ picture = "p09a", hold = 1.0 },
			{ picture = "p09b", hold = 1.4 },
		},
	},
	{ name = "Glare", frames = { { picture = "p10", hold = 1.8 } } },
	{
		name = "Run",
		frames = {
			{ picture = "p11a", hold = 0.9 },
			{ picture = "p11b", hold = 1.0 },
		},
	},
	{
		name = "Cave",
		frames = {
			{ picture = "p12a", hold = 0.9 },
			{ picture = "p12b", hold = 1.2 },
		},
	},
	{ name = "Buried", frames = { { picture = "p13", hold = 2.6 } } },
}

return {
	area = "FrostpeakPass",
	story = {
		loadWait = 5,
		leadShots = 4,
		lead = 0.9,
		blackHold = 0.8,
		skipAt = 1.0,
		skip = "SKIP",
		picture = { width = 1536, height = 864, half = 772, rightFrom = 764 },
		--[[ Uploaded halves, by frame (2026-12-08). ]]
		pictures = {
			p01 = { left = "rbxassetid://122111710493165", right = "rbxassetid://111710805615622" },
			p02a = { left = "rbxassetid://121910895504563", right = "rbxassetid://89640522563531" },
			p02b = { left = "rbxassetid://75739017056002", right = "rbxassetid://99235957654491" },
			p03 = { left = "rbxassetid://138291867363159", right = "rbxassetid://139229730206909" },
			p04 = { left = "rbxassetid://93785704383120", right = "rbxassetid://83747906211127" },
			p05 = { left = "rbxassetid://105143589991621", right = "rbxassetid://89958815721348" },
			p06 = { left = "rbxassetid://117724788167650", right = "rbxassetid://92175583136622" },
			p07a = { left = "rbxassetid://73110700291907", right = "rbxassetid://119963066347217" },
			p07b = { left = "rbxassetid://71919710562177", right = "rbxassetid://107517599253212" },
			p08a = { left = "rbxassetid://101367963016496", right = "rbxassetid://79463895745977" },
			p08b = { left = "rbxassetid://114283501254330", right = "rbxassetid://114252481534820" },
			p09a = { left = "rbxassetid://124984621963737", right = "rbxassetid://108559563430139" },
			p09b = { left = "rbxassetid://123591148402368", right = "rbxassetid://121598147123404" },
			p10 = { left = "rbxassetid://95732031956391", right = "rbxassetid://130480179947777" },
			p11a = { left = "rbxassetid://125455426659290", right = "rbxassetid://98014739614579" },
			p11b = { left = "rbxassetid://71863182971745", right = "rbxassetid://86217937250469" },
			p12a = { left = "rbxassetid://88118902978894", right = "rbxassetid://107584001944813" },
			p12b = { left = "rbxassetid://99070204715744", right = "rbxassetid://127294523255921" },
			p13 = { left = "rbxassetid://118382560492145", right = "rbxassetid://109433137879104" },
		},
		--[[ Rimeheart's own game sounds (`Config/Sounds`) on the big
		     moments, at seconds into a shot. ]]
		sounds = {
			{ shot = "Stand", at = 0, sound = "boss_rime_roll" },
			{ shot = "Roar", at = 0, sound = "boss_rime_pound" },
			{ shot = "Roar", at = 1.0, sound = "boss_rime_roar" },
			{ shot = "Avalanche", at = 1.0, sound = "boss_rime_icefall" },
			{ shot = "Cave", at = 0.9, sound = "boss_rime_icefall" },
			{ shot = "Buried", at = 0.2, sound = "boss_rime_roar" },
		},
		shots = shots,
	},
	look = look,
}
