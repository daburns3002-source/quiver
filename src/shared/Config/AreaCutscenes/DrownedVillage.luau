--!strict
--[[
	The Drowned Village's cutscene, "The Bell" (owner, 2026-12-03): long ago
	a tiny crab watches the village bell swing; the bog rises, the tower
	leans, the bell falls into the lake and the crab moves in. Years of
	barnacles later the heroes reach the flooded square, ripples spread from
	a glow below, the drowned rise, and Old Tollcrab bursts up wearing the
	bell and bangs it: BONG.

	Every picture is a Codex frame drawn from the owner's approved
	storyboard (`assets/concepts/blocky/ui/story/areas.py`, frames d01 to
	d16), cut and uploaded as Thornwood's were. How it moves is ported
	number for number from the Claude Design project "The Bell (Drowned
	Village cutscene)" (`cutscene-village.jsx`): its camera in the groups,
	its own overlays in `worldFx` and `screenFx` below.
]]

local StoryMotion = require(script.Parent.Parent.StoryMotion)
local StoryReframe = require(script.Parent.Parent.Parent.Util.StoryReframe)
local StoryTimeline = require(script.Parent.Parent.Parent.Util.StoryTimeline)

local POOL_OUT = Color3.fromRGB(191, 255, 122)
local POOL_IN = Color3.fromRGB(244, 255, 176)
local LANTERN_OUT = Color3.fromRGB(125, 255, 90)
local LANTERN_IN = Color3.fromRGB(216, 255, 160)
local EYES = Color3.fromRGB(93, 255, 90)

--[[ `fx`: `marks` rings round the swinging bell {frame, x, y}; `bubbles`
     rising in a patch {x0, x1, y0, y1, how many}; `splash` drops thrown up
     {frame, x, y, how many, speed}; `ripples` flat rings and `pool` the
     glow under them {x, y}; `eyes` lit at a frame {x, y, size}; `bong`
     rings off the bell {frame, x, y}; `lant` the green lanterns (flaring
     from a frame, or flickering); `mist` specks sinking across the
     screen. ]]
local LANDSCAPE: { StoryMotion.Group } = {
	{
		f = { 1 },
		s = { 1.0, 1.14 },
		c = { { 640, 360 }, { 780, 410 } },
		e = "drift",
		dIn = 0,
		sparkle = true,
	},
	{
		f = { 2, 3 },
		s = { 1.1, 1.16 },
		c = { { 760, 330 }, { 820, 310 } },
		e = "drift",
		dPair = 0.4,
		fx = { marks = { 3, 830, 270 } },
	},
	{
		f = { 4, 5 },
		s = { 1.04, 1.12 },
		c = { { 640, 360 }, { 700, 380 } },
		e = "drift",
		dPair = 0.5,
		fx = { bubbles = { 560, 1260, 470, 700, 9 } },
	},
	{
		f = { 6, 7 },
		s = { 1.04, 1.18 },
		c = { { 640, 380 }, { 640, 420 } },
		e = "drift",
		dPair = 0.5,
		fx = { bubbles = { 80, 1240, 470, 700, 10 } },
	},
	{
		f = { 8, 9 },
		s = { 1.1, 1.2 },
		c = { { 640, 380 }, { 800, 430 } },
		e = "snap",
		dIn = 0.05,
		dPair = 0.06,
		kicks = { { 9, 0.1 } },
		shakes = { { 9, 12, 3 } },
		fx = { splash = { 9, 930, 590, 26, 460 } },
	},
	{
		f = { 10 },
		s = { 1.12, 1.16 },
		c = { { 640, 380 }, { 650, 370 } },
		e = "drift",
		sway = { 14, 2.2, 0 },
		fx = { bubbles = { 60, 1240, 100, 650, 14 } },
	},
	{
		f = { 11, 12, 13 },
		s = { 1.04, 1.1 },
		c = { { 640, 360 }, { 640, 350 } },
		e = "snap",
		dIn = 0.04,
		dPair = 0.04,
		kicks = { { 11, 0.05 }, { 12, 0.05 }, { 13, 0.06 } },
		fx = { bubbles = { 60, 1240, 80, 560, 12 } },
	},
	{
		f = { 14 },
		s = { 1.0, 1.12 },
		c = { { 640, 380 }, { 640, 400 } },
		e = "drift",
		fx = { mist = 1 },
	},
	{ f = { 15 }, s = { 1.04, 1.08 }, c = { { 640, 380 }, { 640, 370 } }, e = "drift" },
	{
		f = { 16 },
		s = { 1.0, 1.14 },
		c = { { 640, 380 }, { 640, 420 } },
		e = "drift",
		fx = { ripples = { 640, 470 }, pool = { 640, 470 } },
	},
	{
		f = { 17 },
		s = { 1.08, 1.14 },
		c = { { 640, 380 }, { 640, 370 } },
		e = "snap",
		dIn = 0.04,
		shakes = { { 17, 6, 3 } },
	},
	{
		f = { 18, 19 },
		s = { 1.04, 1.12 },
		c = { { 640, 380 }, { 640, 380 } },
		e = "drift",
		dPair = 0.5,
		rumble = 1,
		rumbleTo = 4,
	},
	{
		f = { 20 },
		s = { 1.04, 1.16 },
		c = { { 640, 380 }, { 640, 400 } },
		e = "drift",
		rumble = 4,
		fx = { bubbles = { 300, 980, 100, 500, 12 } },
	},
	{
		f = { 21, 22 },
		s = { 1.1, 1.14 },
		c = { { 640, 360 }, { 640, 350 } },
		e = "snap",
		dIn = 0.04,
		dPair = 0.06,
		kicks = { { 21, 0.12 } },
		shakes = { { 21, 16, 2.2 } },
		rumble = 1,
		fx = {
			splash = { 21, 640, 600, 44, 640 },
			eyes = { frame = 22, pts = { { 630, 250, 40 }, { 745, 250, 40 } } },
		},
	},
	{
		f = { 23 },
		s = { 1.3, 1.1 },
		c = { { 640, 330 }, { 640, 360 } },
		e = "drift",
		dIn = 0.04,
		flash = 23,
		shakes = { { 23, 20, 2.2 } },
		fx = {
			bong = { 23, 620, 200 },
			lant = {
				frame = 23,
				pts = { { 165, 285 }, { 1150, 280 }, { 135, 655 }, { 1140, 655 } },
			},
		},
	},
	{
		f = { 24 },
		s = { 1.12, 1.06 },
		c = { { 640, 360 }, { 640, 360 } },
		e = "snap",
		dIn = 0.04,
		rumble = 1,
		fx = { lant = { pts = { { 90, 170 }, { 1115, 168 } } } },
	},
}

--[[ The tall screen's own camera, by group: a tall screen shows a strip
     of each frame about 405 px wide, so a shot's subject is centred, a
     wide shot is panned across, and the pushes are gentler. ]]
local PORTRAIT: { [number]: { [string]: any } } = {
	[1] = { s = { 1.0, 1.08 }, c = { { 420, 360 }, { 940, 330 } } },
	[2] = { s = { 1.05, 1.1 }, c = { { 420, 420 }, { 790, 300 } } },
	[3] = { s = { 1.0, 1.06 }, c = { { 500, 360 }, { 900, 380 } } },
	[4] = { s = { 1.0, 1.1 }, c = { { 700, 380 }, { 820, 420 } } },
	[5] = { s = { 1.05, 1.12 }, c = { { 740, 380 }, { 900, 430 } }, ec = "drift" },
	[6] = { s = { 1.0, 1.1 }, c = { { 480, 340 }, { 860, 420 } } },
	[7] = { s = { 1.0, 1.06 }, c = { { 760, 380 }, { 770, 400 } } },
	[8] = { s = { 1.0, 1.0 }, c = { { 400, 380 }, { 880, 360 } } },
	[9] = { s = { 1.04, 1.04 }, c = { { 420, 380 }, { 920, 380 } } },
	[10] = { s = { 1.0, 1.12 }, c = { { 640, 400 }, { 640, 440 } } },
	[11] = { s = { 1.04, 1.1 }, c = { { 560, 400 }, { 700, 400 } }, ec = "drift" },
	[12] = { s = { 1.0, 1.04 }, c = { { 340, 400 }, { 920, 400 } } },
	[13] = { s = { 1.0, 1.12 }, c = { { 640, 380 }, { 650, 430 } } },
	[14] = { s = { 1.0, 1.04 }, c = { { 650, 380 }, { 670, 340 } } },
	[15] = { s = { 1.2, 1.0 }, c = { { 640, 300 }, { 660, 380 } } },
	[16] = { s = { 1.06, 1.0 }, c = { { 380, 380 }, { 880, 380 } }, ec = "drift" },
}

--[[ A stepped, filled ellipse of 8 px rows. ]]
local function ellipse(
	pen: StoryMotion.Pen,
	r: StoryMotion.Rects,
	stage: Vector2,
	cam: StoryMotion.Cam,
	cx: number,
	cy: number,
	rx: number,
	ry: number,
	colour: Color3,
	op: number
)
	for dy = -ry, ry - 1, 8 do
		local hw = pen.snapPx(rx * math.sqrt(1 - (dy / ry) * (dy / ry)), 8)
		pen.worldBlock(r, stage, cam, cx - hw, cy + dy, hw * 2, 8, colour, op)
	end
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
	local fx = timed.g.fx :: { [string]: any }
	local gs, ge = timed.gs, timed.ge
	local rnd = pen.rnd
	local marks = fx.marks
	if marks and t >= starts[marks[1]] then
		for k = 0, 2 do
			local a = t - starts[marks[1]] - k * 0.18
			if a >= 0 and a <= 0.9 then
				pen.ring(r, stage, marks[2], marks[3], 70 + 90 * a, 1, (1 - a / 0.9) * 0.8, cam)
			end
		end
	end
	local bubbles = fx.bubbles
	if bubbles then
		local e = pen.env(t, gs - 0.1, ge, 0.2)
		if e > 0 then
			local x0, x1, y0, y1 = bubbles[1], bubbles[2], bubbles[3], bubbles[4]
			for i = 0, bubbles[5] - 1 do
				local u = (t * (0.12 + rnd(i + 600) * 0.1) + rnd(i + 610)) % 1
				pen.sprite(
					r,
					stage,
					"bub",
					3 + (i % 3),
					x0 + rnd(i + 620) * (x1 - x0) + math.sin(t * 1.6 + i * 2) * 10,
					y1 - u * (y1 - y0),
					1,
					e * 0.85 * math.min(1, u * 6, (1 - u) * 4),
					cam
				)
			end
		end
	end
	local ripples = fx.ripples
	if ripples then
		for k = 0, 5 do
			local a = t - (gs - 0.3 + k * 0.28)
			if a >= 0 and a <= 1.8 then
				pen.ring(
					r,
					stage,
					ripples[1],
					ripples[2],
					50 + 560 * a,
					0.38,
					(1 - a / 1.8) * 0.85,
					cam
				)
			end
		end
	end
	local pool = fx.pool
	if pool then
		local p = 0.65 + 0.35 * math.sin(t * 6)
		ellipse(pen, r, stage, cam, pool[1], pool[2], 130, 48, POOL_OUT, 0.28 * p)
		ellipse(pen, r, stage, cam, pool[1], pool[2], 76, 28, POOL_IN, 0.4 * p)
	end
	local splash = fx.splash
	if splash then
		local t0, v = starts[splash[1]], splash[5]
		for i = 0, splash[4] - 1 do
			local a = t - t0 - rnd(i + 700) * 0.08
			if a < 0 or a > 1.5 then
				continue
			end
			local vx = (rnd(i + 710) - 0.5) * 2 * v
			local vy = -(300 + rnd(i + 720) * v)
			pen.sprite(
				r,
				stage,
				"wd",
				5,
				splash[2] + vx * a,
				splash[3] + vy * a + 900 * a * a,
				0.8 + rnd(i + 730) * 0.9,
				pen.c01((1.5 - a) * 2),
				cam
			)
		end
	end
	local eyes = fx.eyes
	if eyes and t >= starts[eyes.frame] then
		local p = pen.c01(0.7 + 0.3 * math.sin((t - starts[eyes.frame]) * 14))
		for _, eye in eyes.pts do
			local x, y, size = eye[1], eye[2], eye[3]
			local h = size / 2
			pen.hollow(r, stage, cam, x - h - 8, y - h - 8, size + 16, size + 16, 8, EYES, 0.85 * p)
			pen.hollow(
				r,
				stage,
				cam,
				x - h - 16,
				y - h - 16,
				size + 32,
				size + 32,
				8,
				EYES,
				0.4 * p
			)
		end
	end
	local bong = fx.bong
	if bong then
		for k = 0, 5 do
			local a = t - (starts[bong[1]] + k * 0.22)
			if a >= 0 and a <= 1.2 then
				pen.ring(
					r,
					stage,
					bong[2],
					bong[3],
					60 + 1000 * a ^ 0.8,
					1,
					(1 - a / 1.2) * 0.8,
					cam
				)
			end
		end
	end
	local lant = fx.lant
	if lant then
		local p = -1
		if lant.frame then
			-- flaring up as the bell is struck
			local a = t - starts[lant.frame]
			if a >= 0 then
				p = pen.c01(0.55 + 0.45 * math.sin(a * 16) * math.exp(-a * 0.8))
					* pen.c01(1.3 - a * 0.3)
			end
		else
			p = pen.c01(0.55 + 0.45 * math.sin(t * 19) * math.sin(t * 7.3 + 1))
		end
		if p >= 0 then
			for _, at in lant.pts do
				pen.worldBlock(r, stage, cam, at[1] - 44, at[2] - 52, 88, 104, LANTERN_OUT, 0.2 * p)
				pen.worldBlock(r, stage, cam, at[1] - 24, at[2] - 32, 48, 64, LANTERN_IN, 0.38 * p)
			end
		end
	end
end

local function screenFx(
	pen: StoryMotion.Pen,
	r: StoryMotion.Rects,
	stage: Vector2,
	list: { StoryMotion.Timed },
	t: number
)
	local mist = pen.window(list, t, "mist", 0.3)
	if mist > 0 then
		local kx = stage.X / 1280
		for i = 0, 21 do
			local u = (t * (0.04 + pen.rnd(i + 500) * 0.05) + pen.rnd(i + 510)) % 1
			pen.sprite(
				r,
				stage,
				"mist",
				5,
				(40 + pen.rnd(i + 520) * 1200) * kx + math.sin(t * 0.8 + i) * 30,
				-20 + u * (stage.Y + 40),
				1,
				mist * 0.6,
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
	     camera, the mist spread across a tall screen. ]]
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
	flashColour = Color3.fromRGB(255, 251, 230),
	ringColour = Color3.fromRGB(244, 250, 210),
	palette = {
		W = Color3.fromRGB(255, 255, 255),
		B = Color3.fromRGB(191, 234, 242),
	},
	dim = {},
	sprites = {
		bub = { ".BBB.", "B...B", "B.W.B", "B...B", ".BBB." },
		wd = { ".W.", "WBW", ".W." },
		mist = { ".B.", "BWB", ".B." },
		spark = { "..W..", "..B..", "WBWBW", "..B..", "..W.." },
	},
	--[[ The sun on the lake, in the first shot. ]]
	sparks = {
		{ 960, 600 },
		{ 1090, 640 },
		{ 1200, 580 },
		{ 880, 680 },
		{ 1020, 560 },
		{ 1150, 690 },
	},
	worldFx = worldFx,
	screenFx = screenFx,
}

local shots: { StoryTimeline.Shot } = {
	{ name = "Village", frames = { { picture = "d01", hold = 2.0 } } },
	{
		name = "Crab",
		frames = {
			{ picture = "d02a", hold = 0.9 },
			{ picture = "d02b", hold = 1.1 },
		},
	},
	{
		name = "Flood",
		frames = {
			{ picture = "d03a", hold = 1.0 },
			{ picture = "d03b", hold = 1.0 },
		},
	},
	{
		name = "Lanterns",
		frames = {
			{ picture = "d04a", hold = 0.9 },
			{ picture = "d04b", hold = 1.0 },
		},
	},
	{
		name = "Fall",
		frames = {
			{ picture = "d05a", hold = 0.9 },
			{ picture = "d05b", hold = 1.1 },
		},
	},
	{ name = "Mud", frames = { { picture = "d06", hold = 1.6 } } },
	{
		name = "Years",
		frames = {
			{ picture = "d07a", hold = 0.8 },
			{ picture = "d07b", hold = 0.8 },
			{ picture = "d07c", hold = 1.2 },
		},
	},
	{ name = "Moonlit", frames = { { picture = "d08", hold = 2.0 } } },
	{ name = "Edge", frames = { { picture = "d09", hold = 1.4 } } },
	{ name = "Ripples", frames = { { picture = "d10", hold = 1.4 } } },
	{ name = "Boots", frames = { { picture = "d11", hold = 1.0 } } },
	{
		name = "Zombies",
		frames = {
			{ picture = "d12a", hold = 0.9 },
			{ picture = "d12b", hold = 1.1 },
		},
	},
	{ name = "Bulge", frames = { { picture = "d13", hold = 1.2 } } },
	{
		name = "Burst",
		frames = {
			{ picture = "d14a", hold = 0.8 },
			{ picture = "d14b", hold = 1.4 },
		},
	},
	{ name = "Bong", frames = { { picture = "d15", hold = 1.6 } } },
	{ name = "Ready", frames = { { picture = "d16", hold = 2.0 } } },
}

return {
	area = "DrownedVillage",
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
			d01 = { left = "rbxassetid://93829020445412", right = "rbxassetid://109941988585258" },
			d02a = { left = "rbxassetid://76080004979623", right = "rbxassetid://102103474511415" },
			d02b = { left = "rbxassetid://96206032063569", right = "rbxassetid://109731377147652" },
			d03a = { left = "rbxassetid://87576812066690", right = "rbxassetid://125672473111226" },
			d03b = { left = "rbxassetid://100807678147160", right = "rbxassetid://115247061771332" },
			d04a = { left = "rbxassetid://125993218660131", right = "rbxassetid://106620892024153" },
			d04b = { left = "rbxassetid://109035870949456", right = "rbxassetid://97621944353169" },
			d05a = { left = "rbxassetid://120273832819559", right = "rbxassetid://88798952117496" },
			d05b = { left = "rbxassetid://98462424146326", right = "rbxassetid://121339404762869" },
			d06 = { left = "rbxassetid://113193696589256", right = "rbxassetid://78083325308369" },
			d07a = { left = "rbxassetid://97619900981939", right = "rbxassetid://136074013420624" },
			d07b = { left = "rbxassetid://127320369522985", right = "rbxassetid://127297976078406" },
			d07c = { left = "rbxassetid://79774660559881", right = "rbxassetid://103281982730841" },
			d08 = { left = "rbxassetid://114058643368236", right = "rbxassetid://88720526616710" },
			d09 = { left = "rbxassetid://128599978617780", right = "rbxassetid://133427347662343" },
			d10 = { left = "rbxassetid://125474209464882", right = "rbxassetid://109280790838853" },
			d11 = { left = "rbxassetid://100030881032769", right = "rbxassetid://86139241408503" },
			d12a = { left = "rbxassetid://121149223656579", right = "rbxassetid://100433341486528" },
			d12b = { left = "rbxassetid://102968605602232", right = "rbxassetid://89730182949354" },
			d13 = { left = "rbxassetid://73574049609621", right = "rbxassetid://84890151705453" },
			d14a = { left = "rbxassetid://99216858458669", right = "rbxassetid://111118326569285" },
			d14b = { left = "rbxassetid://80083460993128", right = "rbxassetid://132289284207635" },
			d15 = { left = "rbxassetid://75103868407822", right = "rbxassetid://137415867107480" },
			d16 = { left = "rbxassetid://100076363205365", right = "rbxassetid://114469899911300" },
		},
		--[[ Old Tollcrab's own game sounds (`Config/Sounds`) on the big
		     moments, at seconds into a shot. ]]
		sounds = {
			{ shot = "Crab", at = 0.9, sound = "boss_toll_ring" },
			{ shot = "Fall", at = 0.9, sound = "fx_splash_wave" },
			{ shot = "Burst", at = 0, sound = "boss_toll_raise" },
			{ shot = "Bong", at = 0, sound = "boss_toll_ring" },
			{ shot = "Ready", at = 0.1, sound = "boss_toll_echo" },
		},
		shots = shots,
	},
	look = look,
}
