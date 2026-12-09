--!strict
--[[
	The Windswept Cliffs' cutscene, "The Bridge" (owner, 2026-12-03): the
	heroes cross a rope bridge in a storm, a plank snaps, lightning shows a
	giant winged shape in the clouds, then the wind stops dead. The clouds
	part below and the Tempest Roc rises beside the bridge, lightning at its
	wingtips; it screeches, one wing beat throws the heroes to the far
	cliff, and it soars up into the storm.

	Every picture is a Codex frame drawn from the owner's approved
	storyboard (`assets/concepts/blocky/ui/story/areas.py`, frames w01 to
	w14), cut and uploaded as Thornwood's were. How it moves is ported
	number for number from the Claude Design project "The Bridge (Windswept
	Cliffs cutscene)" (`cutscene-cliffs.jsx`): its camera in the groups,
	its own overlays in `worldFx` and `screenFx` below.
]]

local StoryMotion = require(script.Parent.Parent.StoryMotion)
local StoryReframe = require(script.Parent.Parent.Parent.Util.StoryReframe)
local StoryTimeline = require(script.Parent.Parent.Parent.Util.StoryTimeline)

local RAIN_NEAR = Color3.fromRGB(180, 198, 220)
local RAIN_FAR = Color3.fromRGB(138, 160, 192)
local PALE = Color3.fromRGB(228, 236, 255)

--[[ `fx`: `rain` and the `gale`'s lines across the screen (by strength);
     `sparks` lightning crackling at points from frame `sparksFrom`;
     `glint` on the Roc's eye; `roar` its screech from a point. ]]
local LANDSCAPE: { StoryMotion.Group } = {
	{
		f = { 1 },
		s = { 1.06, 1.18 },
		c = { { 640, 380 }, { 620, 340 } },
		e = "drift",
		dIn = 0,
		fx = { rain = 1 },
	},
	{
		f = { 2, 3 },
		s = { 1.14, 1.16 },
		c = { { 640, 370 }, { 640, 370 } },
		e = "drift",
		dPair = 0.5,
		sway = { 36, 2.4, 1 },
		fx = { rain = 1 },
	},
	{
		f = { 4, 5 },
		s = { 1.1, 1.14 },
		c = { { 640, 360 }, { 640, 350 } },
		e = "snap",
		dIn = 0.04,
		dPair = 0.06,
		kicks = { { 4, 0.05 }, { 5, 0.05 } },
		shakes = { { 4, 8, 3 }, { 5, 8, 3 } },
		fx = { gale = 1 },
	},
	{
		f = { 6 },
		s = { 1.1, 1.3 },
		c = { { 640, 320 }, { 640, 420 } },
		e = "drift",
		dIn = 0.05,
		kicks = { { 6, 0.1 } },
		shakes = { { 6, 14, 2.5 } },
		fx = { rain = 1 },
	},
	{
		f = { 7 },
		s = { 1.1, 1.1 },
		c = { { 640, 360 }, { 640, 360 } },
		e = "drift",
		dIn = 0.1,
		darken = { 0.3, 0.3 },
		fx = { rain = 1 },
	},
	{
		f = { 8 },
		s = { 1.14, 1.14 },
		c = { { 640, 360 }, { 640, 360 } },
		e = "snap",
		dIn = 0.02,
		kicks = { { 8, 0.07 } },
		shakes = { { 8, 14, 3 } },
		flashes = { { 8, 0, 0.8, 0.22 } },
		fx = { rain = 1 },
	},
	{
		f = { 9 },
		s = { 1.08, 1.14 },
		c = { { 640, 380 }, { 640, 400 } },
		e = "drift",
		fx = { rain = 1 },
	},
	-- the wind stops dead: nothing moves
	{ f = { 10 }, s = { 1.06, 1.06 }, c = { { 640, 360 }, { 640, 360 } }, e = "glide", dIn = 0.08 },
	{
		f = { 11 },
		s = { 1.04, 1.14 },
		c = { { 640, 320 }, { 640, 420 } },
		e = "drift",
		rumble = 1.5,
	},
	{
		f = { 12, 13 },
		s = { 1.2, 1.2 },
		c = { { 640, 420 }, { 640, 300 } },
		e = "glide",
		dIn = 0.04,
		dPair = 0.04,
		kicks = { { 12, 0.1 }, { 13, 0.05 } },
		shakes = { { 12, 22, 2.5 }, { 13, 8, 3 } },
		fx = {
			sparksFrom = 13,
			sparks = {
				{ 130, 150 },
				{ 240, 75 },
				{ 330, 30 },
				{ 480, 110 },
				{ 1180, 110 },
				{ 1100, 70 },
				{ 1230, 40 },
				{ 560, 40 },
			},
		},
	},
	{
		f = { 14 },
		s = { 1.05, 1.2 },
		c = { { 640, 360 }, { 600, 330 } },
		e = "drift",
		fx = { glint = true },
	},
	{
		f = { 15 },
		s = { 1.1, 1.16 },
		c = { { 560, 360 }, { 620, 380 } },
		e = "snap",
		dIn = 0.04,
		kicks = { { 15, 0.08 } },
		shakes = { { 15, 18, 2.2 } },
		flashes = { { 15, 0, 0.55, 0.18 } },
		fx = {
			gale = 1,
			roar = { 440, 250 },
			sparksFrom = 15,
			sparks = {
				{ 610, 130 },
				{ 660, 165 },
				{ 610, 262 },
				{ 330, 438 },
				{ 560, 95 },
				{ 1000, 60 },
			},
		},
	},
	{
		f = { 16, 17 },
		s = { 1.14, 1.2 },
		c = { { 500, 380 }, { 820, 330 } },
		e = "glide",
		dIn = 0.04,
		dPair = 0.06,
		kicks = { { 17, 0.1 } },
		shakes = { { 17, 16, 2.5 } },
		fx = { gale = 1 },
	},
	{
		f = { 18 },
		s = { 1.3, 1.0 },
		c = { { 640, 300 }, { 640, 360 } },
		e = "drift",
		flashes = { { 18, 0.3, 0.75, 0.14 }, { 18, 0.7, 0.75, 0.14 } },
		fx = {
			sparksFrom = 18,
			sparks = {
				{ 210, 300 },
				{ 500, 120 },
				{ 930, 160 },
				{ 860, 410 },
				{ 480, 480 },
				{ 740, 330 },
				{ 300, 130 },
			},
		},
	},
	{
		f = { 19 },
		s = { 1.12, 1.06 },
		c = { { 640, 360 }, { 640, 380 } },
		e = "snap",
		dIn = 0.04,
		rumble = 1.5,
		kicks = { { 19, 0.06 } },
		fx = { rain = 1 },
	},
}

--[[ The tall screen's own camera, by group: a tall screen shows a strip
     of each frame about 405 px wide, so a shot's subject is centred, a
     wide shot is panned across, and the pushes are gentler. ]]
local PORTRAIT: { [number]: { [string]: any } } = {
	[1] = { s = { 1.0, 1.0 }, c = { { 300, 380 }, { 980, 360 } } },
	[2] = { s = { 1.0, 1.0 }, c = { { 360, 370 }, { 900, 370 } } },
	[3] = { s = { 1.0, 1.04 }, c = { { 400, 350 }, { 500, 350 } }, ec = "glide" },
	[4] = { s = { 1.0, 1.15 }, c = { { 620, 340 }, { 630, 420 } } },
	[5] = { s = { 1.0, 1.0 }, c = { { 420, 360 }, { 640, 360 } } },
	[6] = { s = { 1.0, 1.04 } },
	[7] = { s = { 1.0, 1.0 }, c = { { 900, 380 }, { 380, 400 } } },
	[8] = { s = { 1.0, 1.0 } },
	[9] = { s = { 1.0, 1.08 }, c = { { 720, 320 }, { 560, 420 } } },
	[10] = { c = { { 620, 420 }, { 640, 300 } } },
	[11] = { s = { 1.0, 1.12 }, c = { { 600, 400 }, { 600, 420 } } },
	[12] = { s = { 1.0, 1.06 }, c = { { 360, 300 }, { 720, 420 } }, ec = "drift" },
	[13] = { s = { 1.1, 1.14 }, c = { { 480, 340 }, { 900, 400 } } },
	[14] = { s = { 1.2, 1.0 } },
	[15] = { s = { 1.06, 1.0 }, c = { { 380, 360 }, { 860, 380 } }, ec = "drift" },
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
	local sparks = fx.sparks
	if sparks and t >= starts[fx.sparksFrom] then
		local e = pen.env(t, starts[fx.sparksFrom], ge, 0.15)
		for n, at in sparks do
			local i = n - 1
			-- each point crackles on and off, 14 times a second
			local ph = math.floor(t * 14 + i * 3)
			if rnd(ph * 7 + i * 13) <= 0.4 then
				continue
			end
			local jx = math.round((rnd(ph + i) - 0.5) * 24)
			local jy = math.round((rnd(ph * 3 + i) - 0.5) * 24)
			local k = rnd(ph + i * 5)
			pen.sprite(
				r,
				stage,
				if k < 0.35
					then "spark"
					elseif k < 0.6 then "sparkW"
					elseif k < 0.8 then "zigY"
					else "zigW",
				4,
				at[1] + jx,
				at[2] + jy,
				0.8 + rnd(ph + 9) * 0.9,
				e,
				cam
			)
		end
	end
	if fx.glint then
		local w = 0.5 + 0.5 * math.sin((t - gs) * 5)
		local e = pen.env(t, gs, ge, 0.2)
		pen.sprite(r, stage, "sparkW", 6, 405, 205, 0.5 + w * 1.5, e * (0.3 + 0.7 * w), cam)
		pen.sprite(r, stage, "sparkW", 6, 336, 292, 0.4 + w * 0.9, e * (0.2 + 0.6 * w), cam)
	end
	local roar = fx.roar
	if roar then
		local t0 = starts[timed.g.f[1]]
		local a0 = t - t0
		if a0 >= 0 and a0 < 1.2 then
			for i = 0, 15 do
				local th = (rnd(i * 3) - 0.5) * 1.2
				local v = 350 + rnd(i * 7) * 600
				pen.sprite(
					r,
					stage,
					if i % 2 == 1 then "spark" else "sparkW",
					6,
					roar[1] + math.cos(th) * v * a0,
					roar[2] + math.sin(th) * v * a0,
					0.7 + rnd(i + 11) * 0.5,
					pen.c01(1.4 - a0 / 0.9),
					cam
				)
			end
		end
		for k = 0, 4 do
			local a = t - (t0 + k * 0.28)
			if a >= 0 and a <= 1.1 then
				pen.ring(
					r,
					stage,
					roar[1],
					roar[2],
					50 + 900 * a ^ 0.8,
					1,
					(1 - a / 1.1) * 0.75,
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
	local rain = pen.window(list, t, "rain", 0.08)
	if rain > 0 then
		local fallen = stage.Y + 120
		for i = 0, 79 do
			local far = i % 3 == 0
			local y = (t * (if far then 900 else 1300) + rnd(i + 600) * fallen) % fallen - 60
			local x = rnd(i + 610) * (stage.X + 300) - y * 0.35
			for k = 0, 2 do
				pen.block(
					r,
					stage,
					pen.snapPx(x - k * 4, 2),
					pen.snapPx(y + k * 8, 2),
					if far then 2 else 4,
					8,
					if far then RAIN_FAR else RAIN_NEAR,
					rain * (if far then 0.45 else 0.65)
				)
			end
		end
	end
	-- the gale's lines run left to right, the way it blows
	local gale = pen.window(list, t, "gale", 0.08)
	if gale > 0 then
		local kx, ky = stage.X / 1280, stage.Y / 720
		for i = 0, 13 do
			local len = 80 + rnd(i + 300) * 160
			local ph = (t * 1600 + rnd(i + 310) * 900) % 900
			local x = -80 + ph * 1.55 * kx
			pen.block(
				r,
				stage,
				pen.snapPx(x - len, 4),
				pen.snapPx((170 + rnd(i + 320) * 400) * ky, 4),
				pen.snapPx(len, 4),
				if i % 3 == 0 then 6 else 4,
				PALE,
				gale * 0.6 * pen.c01(math.min(x + 80, 1360 * kx - x) / 120)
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
	     camera, the rain and the gale spread across a tall screen. ]]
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
	--[[ Lightning: white (`flashes`). ]]
	flashColour = Color3.fromRGB(255, 255, 255),
	ringColour = PALE,
	palette = {
		w = Color3.fromRGB(255, 255, 255),
		y = Color3.fromRGB(255, 210, 63),
		Y = Color3.fromRGB(255, 246, 184),
	},
	dim = {},
	sprites = {
		spark = { "..Y..", "..y..", "YyYyY", "..y..", "..Y.." },
		sparkW = { "..w..", "..w..", "wwYww", "..w..", "..w.." },
		zigY = { "...Y.", "..yy.", ".yYy.", "..yy.", ".yY.." },
		zigW = { "...w.", "..ww.", ".wYw.", "..ww.", ".ww.." },
	},
	sparks = {},
	worldFx = worldFx,
	screenFx = screenFx,
}

local shots: { StoryTimeline.Shot } = {
	{ name = "Storm", frames = { { picture = "w01", hold = 2.4 } } },
	{
		name = "Bridge",
		frames = {
			{ picture = "w02a", hold = 1.1 },
			{ picture = "w02b", hold = 1.1 },
		},
	},
	{
		name = "Wind",
		frames = {
			{ picture = "w03a", hold = 1.0 },
			{ picture = "w03b", hold = 1.0 },
		},
	},
	{ name = "Plank", frames = { { picture = "w04", hold = 1.6 } } },
	{
		name = "Shape",
		frames = {
			{ picture = "w05a", hold = 1.0 },
			{ picture = "w05b", hold = 0.6 },
		},
	},
	{ name = "Gone", frames = { { picture = "w06", hold = 1.4 } } },
	{ name = "Still", frames = { { picture = "w07", hold = 1.8 } } },
	{ name = "Clouds", frames = { { picture = "w08", hold = 1.4 } } },
	{
		name = "Roc",
		frames = {
			{ picture = "w09a", hold = 1.0 },
			{ picture = "w09b", hold = 1.4 },
		},
	},
	{ name = "Eye", frames = { { picture = "w10", hold = 1.8 } } },
	{ name = "Screech", frames = { { picture = "w11", hold = 1.6 } } },
	{
		name = "Thrown",
		frames = {
			{ picture = "w12a", hold = 0.9 },
			{ picture = "w12b", hold = 1.0 },
		},
	},
	{ name = "Soar", frames = { { picture = "w13", hold = 1.8 } } },
	{ name = "Up", frames = { { picture = "w14", hold = 2.2 } } },
}

return {
	area = "WindsweptCliffs",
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
			w01 = { left = "rbxassetid://78938425656631", right = "rbxassetid://108407556739175" },
			w02a = { left = "rbxassetid://76873961276417", right = "rbxassetid://136220824612057" },
			w02b = { left = "rbxassetid://130629469687430", right = "rbxassetid://91532717348398" },
			w03a = { left = "rbxassetid://89651264935420", right = "rbxassetid://72625383060770" },
			w03b = { left = "rbxassetid://138903585506668", right = "rbxassetid://81346025492743" },
			w04 = { left = "rbxassetid://76619250385789", right = "rbxassetid://103511459497891" },
			w05a = { left = "rbxassetid://119250579831748", right = "rbxassetid://133573219089978" },
			w05b = { left = "rbxassetid://109856921760457", right = "rbxassetid://127080855113879" },
			w06 = { left = "rbxassetid://102474743431965", right = "rbxassetid://75553740262083" },
			w07 = { left = "rbxassetid://86432520803271", right = "rbxassetid://104110459478399" },
			w08 = { left = "rbxassetid://138039761799791", right = "rbxassetid://82023987238627" },
			w09a = { left = "rbxassetid://129025670051095", right = "rbxassetid://74298963148533" },
			w09b = { left = "rbxassetid://99647472186948", right = "rbxassetid://77865397660325" },
			w10 = { left = "rbxassetid://133255987735898", right = "rbxassetid://116189552659282" },
			w11 = { left = "rbxassetid://121078949528210", right = "rbxassetid://113532589581884" },
			w12a = { left = "rbxassetid://103154077375381", right = "rbxassetid://134899343760501" },
			w12b = { left = "rbxassetid://94613594979405", right = "rbxassetid://131820276423548" },
			w13 = { left = "rbxassetid://137479141455103", right = "rbxassetid://126434674709340" },
			w14 = { left = "rbxassetid://117667575303323", right = "rbxassetid://96160495444170" },
		},
		--[[ The Tempest Roc's own game sounds (`Config/Sounds`) on the big
		     moments, at seconds into a shot. ]]
		sounds = {
			{ shot = "Wind", at = 0, sound = "boss_roc_gust" },
			{ shot = "Shape", at = 0, sound = "boss_roc_thunder" },
			{ shot = "Roc", at = 1.0, sound = "boss_roc_thunder" },
			{ shot = "Screech", at = 0, sound = "boss_roc_scream" },
			{ shot = "Thrown", at = 0, sound = "boss_roc_gust" },
			{ shot = "Soar", at = 0.3, sound = "boss_roc_thunder" },
		},
		shots = shots,
	},
	look = look,
}
