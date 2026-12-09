--!strict
--[[
	Thornwood's cutscene, "The Twang" (owner, 2026-12-03): the heroes creep
	into the dark wood, the Warden pokes a web strand, the twang runs along
	it to the Broodmother, her eyes open, and she drops in behind them,
	shrieks, and seals the clearing with webs.

	Every picture is a Codex frame drawn from the owner's approved
	storyboard (`assets/concepts/blocky/ui/story/areas.py`, frames t01 to
	t17), its middle 16:9 band cut into two halves under Roblox's 1024 px
	limit and uploaded through Studio's MCP. How it moves is ported number
	for number from the Claude Design project "The Broodmother's Twang
	(Thornwood cutscene)" (`cutscene-thornwood.jsx`).
]]

local StoryMotion = require(script.Parent.Parent.StoryMotion)
local StoryReframe = require(script.Parent.Parent.Parent.Util.StoryReframe)
local StoryTimeline = require(script.Parent.Parent.Parent.Util.StoryTimeline)

local LEAF_A = { "...oo.", "..olko", ".olldo", "oldddo", "odoo..", "o....." }

local function mirror(rows: { string }): { string }
	local out = {}
	for i, row in rows do
		out[i] = row:reverse()
	end
	return out
end

local LANDSCAPE: { StoryMotion.Group } = {
	{
		f = { 1 },
		s = { 1.0, 1.16 },
		c = { { 640, 360 }, { 615, 335 } },
		e = "drift",
		dIn = 0,
		motes = 1,
		fall = true,
	},
	{
		f = { 2, 3 },
		s = { 1.2, 1.24 },
		c = { { 560, 360 }, { 720, 360 } },
		e = "drift",
		dPair = 0.5,
	},
	{
		f = { 4 },
		s = { 1.04, 1.14 },
		c = { { 640, 330 }, { 700, 320 } },
		e = "drift",
		-- the cocoon wriggles
		shift = { frame = 4, axis = "x", amp = 3, freq = 12, boxes = { { 612, 105, 306, 447 } } },
	},
	{ f = { 5 }, s = { 1.05, 1.16 }, c = { { 600, 380 }, { 640, 360 } }, e = "drift" },
	{
		f = { 6, 7 },
		s = { 1.06, 1.12 },
		c = { { 640, 340 }, { 640, 340 } },
		e = "snap",
		dIn = 0.04,
		dPair = 0.06,
		kicks = { { 7, 0.08 } },
		shakes = { { 7, 9, 3 } },
		twang = { 7, 640, 300 },
	},
	{
		f = { 8 },
		s = { 1.4, 1.4 },
		c = { { 460, 350 }, { 820, 350 } },
		e = "glide",
		dIn = 0.1,
		speed = true,
		pulse = 344,
		darken = { 0, 0.5 },
	},
	{
		f = { 9 },
		s = { 1.0, 1.12 },
		c = { { 640, 360 }, { 640, 380 } },
		e = "drift",
		vig = 1,
		motes = 0.6,
	},
	{
		f = { 10 },
		s = { 1.12, 1.16 },
		c = { { 600, 400 }, { 600, 390 } },
		e = "drift",
		rumble = 1.5,
	},
	{
		f = { 11, 12, 13 },
		s = { 1.04, 1.12 },
		c = { { 640, 360 }, { 640, 350 } },
		e = "drift",
		dIn = 0.04,
		dPair = 0.04,
		kicks = { { 11, 0.05 }, { 12, 0.05 }, { 13, 0.06 } },
		-- two eyes, then five, then all eight
		glow = {
			{ 11, 505, 430, 60 },
			{ 11, 775, 430, 60 },
			{ 12, 440, 320, 32 },
			{ 12, 840, 320, 32 },
			{ 12, 540, 355, 32 },
			{ 13, 740, 355, 32 },
			{ 13, 360, 425, 28 },
			{ 13, 910, 425, 28 },
		},
	},
	{
		f = { 14 },
		s = { 1.0, 1.15 },
		c = { { 640, 380 }, { 640, 400 } },
		e = "drift",
		rumble = 1.5,
	},
	{ f = { 15 }, s = { 1.04, 1.1 }, c = { { 600, 360 }, { 640, 360 } }, e = "drift" },
	{
		f = { 16 },
		s = { 1.0, 1.12 },
		c = { { 700, 300 }, { 760, 300 } },
		e = "snap",
		dIn = 0.05,
		-- the thread's end bobs
		shift = { frame = 16, axis = "y", amp = 4, freq = 6, boxes = { { 784, 330, 38, 36 } } },
	},
	{
		f = { 17, 18 },
		s = { 1.04, 1.14 },
		c = { { 640, 360 }, { 640, 340 } },
		e = "drift",
		dPair = 0.5,
	},
	{
		f = { 19 },
		s = { 1.0, 1.1 },
		c = { { 640, 360 }, { 640, 380 } },
		e = "drift",
		dIn = 0.04,
		kicks = { { 19, 0.08 } },
		shakes = { { 19, 9, 2.5 } },
		glow = {
			{ 19, 586, 347, 18 },
			{ 19, 613, 355, 18 },
			{ 19, 677, 355, 18 },
			{ 19, 703, 347, 18 },
			{ 19, 600, 386, 36 },
			{ 19, 686, 386, 36 },
		},
		glowStyle = "glare",
	},
	{
		f = { 20 },
		s = { 1.2, 1.1 },
		c = { { 640, 380 }, { 640, 380 } },
		e = "snap",
		dIn = 0.04,
		shakes = { { 20, 16, 2.2 } },
		kicks = { { 20, 0.07 } },
		roar = { 640, 470 },
		flash = 20,
		-- the spiderlings bob on their threads
		shift = {
			frame = 20,
			axis = "y",
			amp = 4,
			freq = 7,
			boxes = {
				{ 455, 0, 90, 56 },
				{ 190, 96, 98, 72 },
				{ 320, 44, 95, 70 },
				{ 278, 172, 80, 60 },
				{ 124, 198, 106, 78 },
				{ 52, 408, 114, 82 },
				{ 940, 24, 95, 76 },
				{ 990, 114, 100, 72 },
				{ 1080, 230, 110, 80 },
				{ 1144, 140, 82, 62 },
			},
		},
	},
	{
		f = { 21, 22 },
		s = { 1.06, 1.12 },
		c = { { 640, 360 }, { 640, 350 } },
		e = "snap",
		dIn = 0.04,
		dPair = 0.4,
		rumble = 2,
	},
	{ f = { 23 }, s = { 1.3, 1.0 }, c = { { 640, 330 }, { 640, 360 } }, e = "drift", webs = true },
}

--[[ The tall screen's own camera, by group: a tall screen shows a strip
     of each frame about 405 px wide, so a shot's subject is centred, a
     wide shot is panned across, and the pushes are gentler. ]]
local PORTRAIT: { [number]: { [string]: any } } = {
	[1] = { s = { 1.0, 1.06 }, c = { { 400, 380 }, { 800, 360 } } },
	[2] = { s = { 1.0, 1.0 }, c = { { 330, 360 }, { 900, 360 } } },
	[3] = { s = { 1.0, 1.1 }, c = { { 765, 340 }, { 765, 330 } } },
	[4] = { s = { 1.0, 1.06 }, c = { { 330, 380 }, { 800, 360 } } },
	[5] = { s = { 1.0, 1.06 }, c = { { 700, 340 }, { 700, 340 } } },
	[6] = { s = { 1.3, 1.3 }, c = { { 300, 350 }, { 980, 350 } } },
	[8] = { s = { 1.05, 1.1 }, c = { { 720, 380 }, { 680, 400 } } },
	[9] = { s = { 1.0, 1.06 } },
	[10] = { s = { 1.0, 1.1 } },
	[11] = { s = { 1.0, 1.0 }, c = { { 360, 360 }, { 860, 360 } } },
	[12] = { s = { 1.0, 1.0 }, c = { { 360, 320 }, { 900, 320 } }, ec = "drift" },
	[13] = { s = { 1.0, 1.04 }, c = { { 330, 360 }, { 950, 340 } } },
	[14] = { s = { 1.0, 1.06 } },
	[15] = { s = { 1.12, 1.0 }, c = { { 670, 380 }, { 670, 380 } } },
	[16] = { s = { 1.0, 1.0 }, c = { { 400, 360 }, { 920, 350 } }, ec = "drift" },
}

--[[ The web strands that zip shut on the last shot ({x0, y0, x1, y1}). ]]
local WEBS = {
	{ 0, 90, 170, 200 },
	{ 0, 350, 145, 350 },
	{ 0, 620, 210, 560 },
	{ 400, 0, 470, 95 },
	{ 850, 0, 900, 100 },
	{ 1280, 100, 1100, 170 },
	{ 1280, 360, 1190, 350 },
	{ 1280, 640, 1040, 570 },
	{ 420, 720, 520, 640 },
	{ 860, 720, 800, 640 },
}

--[[ The tall screen: the landscape groups under `PORTRAIT`'s camera,
     with the screen-wide overlays placed for a tall screen. ]]
local function portraitWebs(): { { number } }
	local out = {}
	for i, s in WEBS do
		out[i] = { s[1] * 720 / 1280, s[2] * 1280 / 720, s[3] * 720 / 1280, s[4] * 1280 / 720 }
	end
	return out
end

local look: StoryMotion.Look = {
	image = Vector2.new(1280, 720),
	landscape = {
		stage = Vector2.new(1280, 720),
		base = 1,
		groups = LANDSCAPE,
		fireflies = { count = 14, x = 60, w = 1160, h = 560 },
		fallX = { 100, 1080 },
		speed = { x = 480, span = 900, y = 170, h = 400, fade = 120, back = true },
		zoomFrom = Vector2.new(640, 300),
		motes = { 40, 1200 },
		webs = WEBS,
	},
	portrait = {
		stage = Vector2.new(720, 1280),
		base = 1280 / 720,
		groups = StoryReframe(LANDSCAPE, PORTRAIT),
		fireflies = { count = 16, x = 40, w = 640, h = 1160 },
		fallX = { 60, 600 },
		speed = { x = 380, span = 460, y = 380, h = 520, fade = 100, back = true },
		zoomFrom = Vector2.new(360, 560),
		motes = { 20, 680 },
		webs = portraitWebs(),
	},
	fadeIn = 0.5,
	fadeOut = 0.25,
	flashFor = 0.18,
	flashPeak = 0.45,
	flashColour = Color3.fromRGB(255, 251, 230),
	ringColour = Color3.fromRGB(244, 250, 210),
	palette = {
		o = Color3.fromRGB(29, 53, 16),
		l = Color3.fromRGB(143, 214, 58),
		d = Color3.fromRGB(76, 154, 32),
		k = Color3.fromRGB(29, 58, 40),
		m = Color3.fromRGB(11, 26, 18),
		-- the Broodmother's venom: outline, body, shadow, highlight
		p = Color3.fromRGB(58, 16, 72),
		q = Color3.fromRGB(154, 47, 192),
		r = Color3.fromRGB(106, 31, 138),
		t = Color3.fromRGB(240, 138, 248),
	},
	dim = {},
	sprites = {
		leafA = LEAF_A,
		leafB = mirror(LEAF_A),
		leafC = { ".oooo.", "olllko", "oddddo", ".oooo." },
		venom = { ".pp..", "pqtp.", "pqqqp", "prrqp", ".ppp." },
		mote = { ".k.", "kmk", ".k." },
	},
	sparks = {},
	glowColour = Color3.fromRGB(255, 42, 58),
	roarSprite = "venom",
	lineColour = Color3.fromRGB(232, 230, 244),
	pulseColour = Color3.fromRGB(255, 255, 255),
	pulseHead = Color3.fromRGB(255, 246, 184),
	webColour = Color3.fromRGB(255, 255, 255),
}

local shots: { StoryTimeline.Shot } = {
	{ name = "Edge", frames = { { picture = "t01", hold = 2.2 } } },
	{
		name = "Creep",
		frames = { { picture = "t02a", hold = 1.0 }, { picture = "t02b", hold = 1.0 } },
	},
	{ name = "Cocoon", frames = { { picture = "t03", hold = 1.6 } } },
	{ name = "Poke", frames = { { picture = "t04", hold = 1.4 } } },
	{
		name = "Twang",
		frames = { { picture = "t05a", hold = 0.8 }, { picture = "t05b", hold = 1.0 } },
	},
	{ name = "Shiver", frames = { { picture = "t06", hold = 2.2 } } },
	{ name = "Web", frames = { { picture = "t07", hold = 1.8 } } },
	{ name = "Leg", frames = { { picture = "t08", hold = 1.2 } } },
	{
		name = "Eyes",
		frames = {
			{ picture = "t09a", hold = 0.7 },
			{ picture = "t09b", hold = 0.6 },
			{ picture = "t09c", hold = 0.9 },
		},
	},
	{ name = "Grin", frames = { { picture = "t10", hold = 1.4 } } },
	{ name = "Quiet", frames = { { picture = "t11", hold = 1.6 } } },
	{ name = "Thread", frames = { { picture = "t12", hold = 1.4 } } },
	{
		name = "Turn",
		frames = { { picture = "t13a", hold = 0.9 }, { picture = "t13b", hold = 0.8 } },
	},
	{ name = "Behind", frames = { { picture = "t14", hold = 1.8 } } },
	{ name = "Shriek", frames = { { picture = "t15", hold = 1.6 } } },
	{
		name = "Ready",
		frames = { { picture = "t16a", hold = 1.0 }, { picture = "t16b", hold = 1.0 } },
	},
	{ name = "Sealed", frames = { { picture = "t17", hold = 2.2 } } },
}

return {
	area = "Thornwood",
	story = {
		loadWait = 5,
		leadShots = 4,
		lead = 0.9,
		blackHold = 0.8,
		skipAt = 1.0,
		skip = "SKIP",
		picture = { width = 1536, height = 864, half = 772, rightFrom = 764 },
		--[[ Uploaded halves, by frame (2026-12-03). ]]
		pictures = {
			t01 = { left = "rbxassetid://86084351084115", right = "rbxassetid://104380447336146" },
			t02a = { left = "rbxassetid://137251573434446", right = "rbxassetid://94169283808470" },
			t02b = { left = "rbxassetid://86728182147010", right = "rbxassetid://81501064172135" },
			t03 = { left = "rbxassetid://133072511709299", right = "rbxassetid://127777411502303" },
			t04 = { left = "rbxassetid://136246669904343", right = "rbxassetid://118985600798041" },
			t05a = { left = "rbxassetid://94516088820393", right = "rbxassetid://124396327850220" },
			t05b = { left = "rbxassetid://121447313280700", right = "rbxassetid://129563580018834" },
			t06 = { left = "rbxassetid://88046583164300", right = "rbxassetid://100873722871394" },
			t07 = { left = "rbxassetid://71333777023078", right = "rbxassetid://98249421159313" },
			t08 = { left = "rbxassetid://123715692507841", right = "rbxassetid://110181256798191" },
			t09a = { left = "rbxassetid://103232780758941", right = "rbxassetid://87103541935610" },
			t09b = { left = "rbxassetid://96292421290848", right = "rbxassetid://103093384645213" },
			t09c = { left = "rbxassetid://82202353516252", right = "rbxassetid://94024211550903" },
			t10 = { left = "rbxassetid://92900992705152", right = "rbxassetid://135378050284586" },
			t11 = { left = "rbxassetid://122734332789982", right = "rbxassetid://116503103003065" },
			t12 = { left = "rbxassetid://84147230847102", right = "rbxassetid://89534064397275" },
			t13a = { left = "rbxassetid://125515315293306", right = "rbxassetid://77789375705822" },
			t13b = { left = "rbxassetid://129805828684902", right = "rbxassetid://121459517179133" },
			t14 = { left = "rbxassetid://127409492777390", right = "rbxassetid://109854095390435" },
			t15 = { left = "rbxassetid://115594474867900", right = "rbxassetid://98388059798281" },
			t16a = { left = "rbxassetid://72163812648117", right = "rbxassetid://98371651042349" },
			t16b = { left = "rbxassetid://134751001005976", right = "rbxassetid://139406743500303" },
			t17 = { left = "rbxassetid://131088409635696", right = "rbxassetid://115638060264487" },
		},
		--[[ The Broodmother's own game sounds (`Config/Sounds`) on the big
		     moments, at seconds into a shot. ]]
		sounds = {
			{ shot = "Twang", at = 0.8, sound = "boss_brood_web_pull" },
			{ shot = "Shiver", at = 0, sound = "boss_brood_web_spin" },
			{ shot = "Behind", at = 0, sound = "boss_brood_web_windup" },
			{ shot = "Shriek", at = 0, sound = "boss_brood_summon" },
			{ shot = "Sealed", at = 0.1, sound = "boss_brood_web_shot" },
		},
		shots = shots,
	},
	look = look,
}
