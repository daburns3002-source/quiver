--!strict
--[[
	Bogheart Caverns' cutscene, "The Island" (owner, 2026-12-03): the heroes
	climb down a glowing crack into the dark, follow the glowcaps, hear a
	deep GULP as the water rises round their boots, hop to a mossy island
	in a glowing lake, and find it breathing: it opens two enormous eyes,
	rises as Grandmother Gulp, tips them into the shallows and gulps the
	bog into a wave.

	Every picture is a Codex frame drawn from the owner's approved
	storyboard (`assets/concepts/blocky/ui/story/areas.py`, frames c01 to
	c16), cut and uploaded as Thornwood's were. How it moves is ported
	number for number from the Claude Design project "The Island (Bogheart
	Caverns cutscene)" (`cutscene-caverns.jsx`): its camera in the groups,
	its own overlays in `worldFx` and `screenFx` below.
]]

local StoryMotion = require(script.Parent.Parent.StoryMotion)
local StoryReframe = require(script.Parent.Parent.Parent.Util.StoryReframe)
local StoryTimeline = require(script.Parent.Parent.Parent.Util.StoryTimeline)

local CRACK = Color3.fromRGB(156, 255, 58)
local CRYSTAL = Color3.fromRGB(125, 255, 74)
local CAPS = Color3.fromRGB(214, 255, 90)
local GOLD = Color3.fromRGB(255, 210, 63)
local PALE_GOLD = Color3.fromRGB(255, 246, 184)
local GLINT_TIP = Color3.fromRGB(255, 226, 58)
local SWELL = Color3.fromRGB(230, 220, 255)
local BOOT_RING = Color3.fromRGB(230, 251, 255)

--[[ Where the six boots stand in the rising water. ]]
local BOOTS =
	{ { 225, 300 }, { 370, 285 }, { 545, 285 }, { 740, 285 }, { 955, 290 }, { 1130, 275 } }
local GLINT_NEAR = { { -20, -4 }, { 16, -4 }, { -4, -20 }, { -4, 16 } }
local GLINT_FAR = { { -28, -4 }, { 24, -4 }, { -4, -28 }, { -4, 24 } }

--[[ `fx`: `glows` pulsing outlines (`glow`: x, y, size, colour, radians a
     second, seconds after the group starts); `glints` on the opening eyes;
     `bigRing` the swell at a frame; `ripples` round the boots from a
     frame; `puffs` of spores above points; `splash` drops thrown up from
     points at a frame; `drip` water running off the toad;
     `motes` rising and `pebbles` falling across the screen. ]]
type Glow = { x: number, y: number, size: number, colour: Color3, rate: number, delay: number }

local function glow(
	x: number,
	y: number,
	size: number,
	colour: Color3,
	rate: number,
	delay: number
): Glow
	return { x = x, y = y, size = size, colour = colour, rate = rate, delay = delay }
end

local LANDSCAPE: { StoryMotion.Group } = {
	{
		f = { 1 },
		s = { 1.0, 1.14 },
		c = { { 640, 360 }, { 660, 430 } },
		e = "drift",
		dIn = 0,
		fx = {
			glows = {
				glow(560, 585, 64, CRACK, 5, 0),
				glow(700, 575, 72, CRACK, 5, 0.2),
				glow(840, 580, 64, CRACK, 5, 0.1),
				glow(930, 590, 52, CRACK, 5, 0.3),
			},
		},
	},
	{
		f = { 2, 3 },
		s = { 1.2, 1.24 },
		c = { { 640, 300 }, { 640, 420 } },
		e = "glide",
		dPair = 0.5,
		fx = { pebbles = 1 },
	},
	{
		f = { 4 },
		s = { 1.04, 1.1 },
		c = { { 660, 330 }, { 690, 320 } },
		e = "drift",
		vig = 1,
		fx = { glows = { glow(830, 150, 80, CRYSTAL, 6, 0) } },
	},
	{
		f = { 5, 6 },
		s = { 1.14, 1.14 },
		c = { { 560, 360 }, { 720, 360 } },
		e = "glide",
		dPair = 0.5,
		fx = {
			glows = {
				glow(340, 230, 110, CAPS, 5, 0),
				glow(688, 200, 60, CAPS, 6, 0.3),
				glow(790, 285, 48, CAPS, 6, 0.6),
				glow(1215, 200, 56, CAPS, 6, 0.9),
				glow(1150, 280, 40, CAPS, 6, 1.1),
			},
		},
	},
	{
		f = { 7, 8 },
		s = { 1.08, 1.12 },
		c = { { 640, 360 }, { 640, 340 } },
		e = "snap",
		dIn = 0.04,
		dPair = 0.06,
		kicks = { { 7, 0.06 } },
		shakes = { { 7, 9, 3 } },
		fx = { bigRing = 7, ripples = 8 },
	},
	{
		f = { 9 },
		s = { 1.1, 1.16 },
		c = { { 640, 330 }, { 640, 350 } },
		e = "drift",
		dIn = 0.04,
		shakes = { { 9, 9, 3 } },
		fx = { bigRing = 9, puffs = { { 235, 70 }, { 375, 195 }, { 1100, 105 }, { 975, 190 } } },
	},
	{
		f = { 10 },
		s = { 1.16, 1.02 },
		c = { { 640, 380 }, { 640, 360 } },
		e = "drift",
		fx = { motes = 1, glows = { glow(610, 395, 120, GOLD, 2.2, 0) } },
	},
	{
		f = { 11, 12 },
		s = { 1.08, 1.12 },
		c = { { 640, 360 }, { 640, 360 } },
		e = "snap",
		dIn = 0.04,
		dPair = 0.04,
		kicks = { { 11, 0.05 }, { 12, 0.05 } },
		fx = { splash = { frame = 12, pts = { { 70, 570 }, { 380, 610 }, { 740, 650 } } } },
	},
	{
		f = { 13 },
		s = { 1.04, 1.04 },
		c = { { 640, 380 }, { 640, 380 } },
		e = "drift",
		breath = 0.1,
	},
	{
		f = { 14 },
		s = { 1.0, 1.15 },
		c = { { 640, 380 }, { 700, 500 } },
		e = "drift",
		fx = { glows = { glow(700, 610, 150, GOLD, 5, 0), glow(560, 640, 90, PALE_GOLD, 5, 0.15) } },
	},
	{
		f = { 15 },
		s = { 1.12, 1.12 },
		c = { { 640, 330 }, { 560, 420 } },
		e = "snap",
		dIn = 0.04,
		shakes = { { 15, 12, 3 } },
		kicks = { { 15, 0.02 } },
	},
	{
		f = { 16 },
		s = { 1.0, 1.1 },
		c = { { 640, 330 }, { 640, 300 } },
		e = "snap",
		dIn = 0.05,
		kicks = { { 16, 0.1 } },
		fx = { glints = { { 456, 258 }, { 828, 262 } } },
	},
	{
		f = { 17, 18 },
		s = { 1.1, 1.14 },
		c = { { 640, 440 }, { 640, 300 } },
		e = "glide",
		dPair = 0.4,
		rumble = 2,
		shakes = { { 17, 8, 2.5 } },
		fx = { drip = true },
	},
	{
		f = { 19, 20 },
		s = { 1.12, 1.12 },
		c = { { 560, 300 }, { 700, 450 } },
		e = "glide",
		dIn = 0.04,
		dPair = 0.1,
		speed = true,
		shakes = { { 20, 12, 2.5 } },
		fx = {
			splash = {
				frame = 20,
				pts = { { 150, 500 }, { 480, 520 }, { 900, 600 }, { 1130, 560 } },
			},
		},
	},
	{
		f = { 21 },
		s = { 1.1, 1.0 },
		c = { { 640, 360 }, { 640, 360 } },
		e = "snap",
		dIn = 0.04,
		shakes = { { 21, 18, 2 } },
		kicks = { { 21, 0.07 } },
		roar = { 640, 400 },
		flash = 21,
	},
	{
		f = { 22 },
		s = { 1.14, 1.04 },
		c = { { 640, 360 }, { 640, 360 } },
		e = "snap",
		dIn = 0.04,
		rumble = 1,
	},
}

--[[ The tall screen's own camera, by group: a tall screen shows a strip
     of each frame about 405 px wide, so a shot's subject is centred, a
     wide shot is panned across, and the pushes are gentler. ]]
local PORTRAIT: { [number]: { [string]: any } } = {
	[1] = { s = { 1.0, 1.06 }, c = { { 380, 380 }, { 820, 420 } } },
	[2] = { c = { { 520, 300 }, { 520, 420 } } },
	[3] = { s = { 1.0, 1.0 }, c = { { 360, 340 }, { 900, 330 } } },
	[4] = { s = { 1.0, 1.0 }, c = { { 400, 360 }, { 860, 400 } } },
	[5] = { s = { 1.04, 1.08 } },
	[6] = { s = { 1.0, 1.06 }, c = { { 360, 360 }, { 860, 380 } } },
	[7] = { s = { 1.1, 1.0 }, c = { { 330, 420 }, { 700, 360 } } },
	[8] = { s = { 1.0, 1.04 }, c = { { 280, 360 }, { 900, 360 } }, ec = "glide" },
	[9] = { s = { 1.0, 1.0 }, c = { { 480, 380 }, { 780, 380 } } },
	[10] = { s = { 1.0, 1.12 }, c = { { 620, 340 }, { 760, 480 } } },
	[11] = { s = { 1.0, 1.0 }, c = { { 480, 340 }, { 800, 360 } }, ec = "drift" },
	[12] = { s = { 1.0, 1.06 }, c = { { 480, 330 }, { 800, 320 } }, ec = "drift" },
	[13] = { c = { { 520, 440 }, { 760, 300 } } },
	[14] = { c = { { 300, 280 }, { 900, 460 } } },
	[16] = { s = { 1.08, 1.0 }, c = { { 340, 360 }, { 860, 360 } }, ec = "drift" },
}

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
	local glows = fx.glows
	if glows then
		local e = pen.env(t, gs - 0.1, ge, 0.2)
		for i, spot: Glow in glows do
			local a = t - gs - spot.delay
			if a < 0 then
				continue
			end
			local x, y, size, colour = spot.x, spot.y, spot.size, spot.colour
			local p = 0.5 + 0.5 * math.sin(a * spot.rate + (i - 1) * 1.3)
			local op = pen.c01(0.3 + 0.7 * p) * pen.c01(a / 0.2) * e
			local h = size / 2
			local th = if size > 30 then 8 else 4
			pen.hollow(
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
			pen.hollow(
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
	end
	local glints = fx.glints
	if glints then
		local a = t - gs - 0.1
		local p = if a >= 0 and a <= 1.2 then math.max(0, math.sin(a * math.pi * 2 / 0.6)) else 0
		if p >= 0.05 then
			for _, at in glints do
				local x, y = at[1], at[2]
				pen.worldBlock(r, stage, cam, x - 8, y - 8, 16, 16, PALE_GOLD, p)
				for _, d in GLINT_NEAR do
					pen.worldBlock(r, stage, cam, x + d[1], y + d[2], 8, 8, PALE_GOLD, p * 0.85)
				end
				for _, d in GLINT_FAR do
					pen.worldBlock(r, stage, cam, x + d[1], y + d[2], 4, 8, GLINT_TIP, p * 0.6)
				end
			end
		end
	end
	local bigRing = fx.bigRing
	if bigRing then
		for k = 0, 1 do
			local a = t - (starts[bigRing] + k * 0.35)
			if a >= 0 and a <= 1.4 then
				pen.ring(
					r,
					stage,
					640,
					520,
					80 + 900 * a ^ 0.8,
					0.5,
					(1 - a / 1.4) * 0.8,
					cam,
					SWELL
				)
			end
		end
	end
	local ripples = fx.ripples
	if ripples and t >= starts[ripples] then
		for i, boot in BOOTS do
			for k = 0, 1 do
				local a = ((t - starts[ripples]) * 0.9 + k * 0.5 + (i - 1) * 0.13) % 1
				pen.ring(
					r,
					stage,
					boot[1],
					boot[2] + 22,
					40 + a * 70,
					0.3,
					(1 - a) * 0.85,
					cam,
					BOOT_RING
				)
			end
		end
	end
	local puffs = fx.puffs
	if puffs then
		local e = pen.env(t, gs - 0.05, ge, 0.15)
		if e > 0 then
			for k, at in puffs do
				for i = 0, 2 do
					local q = ((t - gs) * 1.3 + i / 3 + (k - 1) * 0.21) % 1
					pen.sprite(
						r,
						stage,
						"puffc",
						5,
						at[1] + (i - 1) * 16 + math.sin(q * 6 + (k - 1)) * 8,
						at[2] - q * 60,
						0.7 + q * 1.4,
						e * (1 - q) * 0.95,
						cam
					)
				end
			end
		end
	end
	local splash = fx.splash
	if splash then
		local a = t - starts[splash.frame]
		if a >= 0 and a <= 0.9 then
			for n, at in splash.pts do
				local k = n - 1
				for i = 0, 8 do
					local vx = (rnd(i + k * 13) - 0.5) * 260
					local vy = -280 - rnd(i + k * 7 + 5) * 260
					pen.sprite(
						r,
						stage,
						"drop",
						5,
						at[1] + vx * a,
						at[2] + vy * a + 900 * a * a,
						1,
						pen.c01(1.5 - a * 1.4),
						cam
					)
				end
			end
		end
	end
	if fx.drip then
		local e = pen.env(t, gs, ge, 0.25)
		if e > 0 then
			for i = 0, 27 do
				local u = (t * (0.9 + rnd(i + 60) * 0.5) + rnd(i + 70)) % 1
				pen.sprite(
					r,
					stage,
					"drop",
					5,
					90 + rnd(i + 80) * 1100,
					150 + rnd(i + 90) * 250 + u * u * 430,
					1,
					e * (1 - u * 0.5),
					cam
				)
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
	local rnd = pen.rnd
	local kx = stage.X / 1280
	local motes = pen.window(list, t, "motes", 0.3)
	if motes > 0 then
		for i = 0, 21 do
			local u = (t * (0.04 + rnd(i + 500) * 0.05) + rnd(i + 510)) % 1
			pen.sprite(
				r,
				stage,
				"mote",
				4,
				(40 + rnd(i + 520) * 1200) * kx + math.sin(t * 0.8 + i) * 30,
				stage.Y + 20 - u * (stage.Y + 40),
				1,
				motes * (0.5 + 0.5 * math.sin(t * 3 + i * 2)),
				pen.screen
			)
		end
	end
	local pebbles = pen.window(list, t, "pebbles", 0.3)
	if pebbles > 0 then
		for i = 0, 8 do
			local u = (t * (0.5 + rnd(i + 200) * 0.4) + rnd(i + 210)) % 1
			pen.sprite(
				r,
				stage,
				"peb",
				4,
				(120 + rnd(i + 220) * 1040) * kx,
				-20 + u * (stage.Y + 40),
				1,
				pebbles,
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
	     camera, the screen-wide overlays spread across a tall screen. ]]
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
		y = GOLD,
		Y = PALE_GOLD,
		n = Color3.fromRGB(107, 90, 72),
		u = Color3.fromRGB(168, 148, 120),
		a = Color3.fromRGB(234, 252, 255),
		b = Color3.fromRGB(95, 214, 224),
		e = Color3.fromRGB(246, 210, 222),
		c = Color3.fromRGB(232, 154, 184),
	},
	dim = {},
	sprites = {
		mote = { ".y.", "yYy", ".y." },
		peb = { ".uu.", "unnu", ".nn." },
		drop = { ".a.", "aab", ".b." },
		puffc = { ".ee.e.", "eeeeee", "eecee.", ".eeee." },
	},
	sparks = {},
	--[[ What her gulp throws: bog water. ]]
	roarSprite = "drop",
	worldFx = worldFx,
	screenFx = screenFx,
}

local shots: { StoryTimeline.Shot } = {
	{ name = "Crack", frames = { { picture = "c01", hold = 1.8 } } },
	{
		name = "Climb",
		frames = {
			{ picture = "c02a", hold = 1.0 },
			{ picture = "c02b", hold = 1.2 },
		},
	},
	{ name = "Dark", frames = { { picture = "c03", hold = 1.6 } } },
	{
		name = "Glowcaps",
		frames = {
			{ picture = "c04a", hold = 1.0 },
			{ picture = "c04b", hold = 1.4 },
		},
	},
	{
		name = "Gulp",
		frames = {
			{ picture = "c05a", hold = 1.0 },
			{ picture = "c05b", hold = 1.0 },
		},
	},
	{ name = "Again", frames = { { picture = "c06", hold = 1.4 } } },
	{ name = "Lake", frames = { { picture = "c07", hold = 2.2 } } },
	{
		name = "Hop",
		frames = {
			{ picture = "c08a", hold = 0.8 },
			{ picture = "c08b", hold = 1.0 },
		},
	},
	{ name = "Island", frames = { { picture = "c09", hold = 1.6 } } },
	{ name = "Glow", frames = { { picture = "c10", hold = 1.2 } } },
	{ name = "Shift", frames = { { picture = "c11", hold = 1.0 } } },
	{ name = "Eyes", frames = { { picture = "c12", hold = 1.4 } } },
	{
		name = "Rise",
		frames = {
			{ picture = "c13a", hold = 1.0 },
			{ picture = "c13b", hold = 1.2 },
		},
	},
	{
		name = "Slide",
		frames = {
			{ picture = "c14a", hold = 0.8 },
			{ picture = "c14b", hold = 0.9 },
		},
	},
	{ name = "Wave", frames = { { picture = "c15", hold = 1.6 } } },
	{ name = "Brace", frames = { { picture = "c16", hold = 2.0 } } },
}

return {
	area = "BogheartCaverns",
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
			c01 = { left = "rbxassetid://77151968870803", right = "rbxassetid://125482885736088" },
			c02a = { left = "rbxassetid://90893952800064", right = "rbxassetid://136238841497935" },
			c02b = { left = "rbxassetid://75198183916895", right = "rbxassetid://130728398240576" },
			c03 = { left = "rbxassetid://117785856155229", right = "rbxassetid://85466173473131" },
			c04a = { left = "rbxassetid://127482530094100", right = "rbxassetid://139635801144804" },
			c04b = { left = "rbxassetid://91162780790057", right = "rbxassetid://104552978153596" },
			c05a = { left = "rbxassetid://117778219693260", right = "rbxassetid://126299348714741" },
			c05b = { left = "rbxassetid://118989623685782", right = "rbxassetid://74949545608246" },
			c06 = { left = "rbxassetid://135337707741308", right = "rbxassetid://126018745601331" },
			c07 = { left = "rbxassetid://125057737966662", right = "rbxassetid://131079427478331" },
			c08a = { left = "rbxassetid://97614877423537", right = "rbxassetid://135407018993207" },
			c08b = { left = "rbxassetid://135851830260452", right = "rbxassetid://80830677458208" },
			c09 = { left = "rbxassetid://124434408316121", right = "rbxassetid://105798083333573" },
			c10 = { left = "rbxassetid://93848007989906", right = "rbxassetid://106768718656779" },
			c11 = { left = "rbxassetid://83597661973822", right = "rbxassetid://140362904742978" },
			c12 = { left = "rbxassetid://78392838429452", right = "rbxassetid://137524142426528" },
			c13a = { left = "rbxassetid://90707342979258", right = "rbxassetid://76389031661926" },
			c13b = { left = "rbxassetid://110382936435182", right = "rbxassetid://73876583341388" },
			c14a = { left = "rbxassetid://75547455042971", right = "rbxassetid://86254594768049" },
			c14b = { left = "rbxassetid://136716165113007", right = "rbxassetid://123678675329445" },
			c15 = { left = "rbxassetid://123804151674551", right = "rbxassetid://115485187408660" },
			c16 = { left = "rbxassetid://74515068891579", right = "rbxassetid://108190473455549" },
		},
		--[[ Grandmother Gulp's own game sounds (`Config/Sounds`) on the big
		     moments, at seconds into a shot. ]]
		sounds = {
			{ shot = "Gulp", at = 0, sound = "boss_gulp_inhale" },
			{ shot = "Again", at = 0, sound = "boss_gulp_inhale" },
			{ shot = "Rise", at = 0, sound = "boss_gulp_slide" },
			{ shot = "Slide", at = 0.8, sound = "fx_splash_wave" },
			{ shot = "Wave", at = 0, sound = "boss_gulp_spit" },
		},
		shots = shots,
	},
	look = look,
}
