--!strict
--[[
	The NEW ENEMY! screen (owner, 2026-10-25: "NEW ENEMY! screens for each
	enemy besides bosses. this screen should have a picture and brief
	description of each enemy. also the banner that they appear on should be
	themed to the area they are discovered in"), drawn by `UI/NewEnemyScreen`.

	The first time a player ever meets a kind of enemy (the save's
	`enemyCards`; once a visit only when there is no save to ask), its
	screen comes up and the run holds until GOT IT! is pressed (owner's
	pick, 2026-10-25): `RunSession.meetEnemy`.

	Every description says how the enemy attacks and how to be careful
	(owner, 2026-12-06: "the cards should clearly tell the player how the
	enemy attacks or how to be careful"), in words that fit all four
	classes: never "shoot" or "arrows". `tests/NewEnemies.spec` holds that.

	Each area's screen is the owner's approved Codex sheet, 1:1
	(`assets/concepts/blocky/ui/new_enemy/sheet_<area>_a.png`), with its
	picture window, name plate and description box emptied by Codex; the
	banner, the area's plaque and GOT IT! are the sheet's own. The game puts
	the enemy's picture, name and description in, at the boxes below,
	measured in the sheet's pixels (1024 × 1536, { x, y, w, h } from its
	top left). Cut and halved by `assets/ui/new_enemy/cutout.py` (Roblox
	shrinks anything over 1024 px), the sheet's dark ground cut away and an
	ink border drawn round the card (owner: "make sure theres a border on
	the card"), uploaded through Studio's MCP.

	Keyed by the kind's `EnemyConfig.displayName`. The sheet is the stage's
	area's (`Balance.Stages` `area`), or the enemy's own `area` in a stage
	with none. Areas 1-6.
]]

export type Box = { x: number, y: number, w: number, h: number }

export type Sheet = {
	--[[ The sheet's top and bottom halves, 1024 × 768 each. ]]
	top: string,
	bottom: string,
	--[[ Where the enemy stands: a square whose bottom edge is the window's
	     ground. ]]
	picture: Box,
	name: Box,
	description: Box,
	--[[ The sheet's GOT IT! button, pressed where it is drawn. ]]
	button: Box,
	--[[ The description's colour, as the sheet writes it. ]]
	text: Color3,
}

export type Enemy = {
	name: string,
	description: string,
	picture: string,
	--[[ The area it is from, for a stage without one. ]]
	area: string,
	--[[ Out of the game but kept here, so it shows on neither the loading
	     screen nor the dex. The Drowned Village's three were until they
	     were built (2026-11-07 to 2026-12-06); the Ember Wilf was, until the
	     owner took it out for good on 2026-11-01. ]]
	benched: boolean?,
	--[[ Another enemy's spawn, not one of its area's four (owner,
	     2026-12-05: "there should be 4 new enemies ... for each area"): its
	     NEW ENEMY! screen still shows, the dex leaves it out. ]]
	spawn: boolean?,
	--[[ A mini boss with a model of its own (`Config/MiniBosses` `as`): it
	     stands once in one level, so like a spawn it has its card and the
	     dex's page of four leaves it out. ]]
	miniBoss: boolean?,
}

local WHITE = Color3.fromRGB(248, 248, 240)

local NewEnemies = {
	--[[ How a first meeting is shown. True: this screen, the run held until
	     GOT IT! (the owner's pick of 2026-10-25). False (owner, 2026-11-14,
	     after the kid playtest: four of these stopped the first ten minutes,
	     two inside one fight; "Build top 5"): a NEW! name tag over the enemy
	     for `tagFor` seconds and nothing held. On again since 2026-12-06
	     (owner: "the new enemy cards are not popping up anymore as they did
	     before ... they need to appear the first time a new enemy is
	     seen"), and now once ever, not once a visit. ]]
	card = true,
	tagFor = 2.6,
	--[[ The tag's size in points, its letters' sizes, and how high over the
	     enemy's middle it floats, in studs. ]]
	tagSize = Vector2.new(260, 64),
	tagNewSize = 22,
	tagNameSize = 30,
	tagLift = 4.2,
	tagNew = Color3.fromRGB(255, 214, 64),
	canvas = Vector2.new(1024, 1536),
	--[[ Share of the screen's height the sheet fills (the end screens' 97%,
	     less, so the room's edge still frames it), and how dark the room is
	     behind it (0 clear, 1 black). ]]
	height = 0.94,
	shade = 0.6,
	--[[ The names' and descriptions' largest letters, in sheet pixels (the
	     sheet's own sizes), and the names' ink outline. ]]
	nameSize = 72,
	descriptionSize = 44,
	ink = Color3.fromRGB(27, 27, 43),
	inkWidth = 7,
	--[[ Seconds: the sheet drops in from above and settles, and on GOT IT!
	     dips and sweeps back up (owner, 2026-10-25: "a smooth animation when
	     the card comes in and when it leaves"). GOT IT! is ignored until it
	     has landed, so a press meant for the fight does not close it unread.
	     `overshoot` is how far it swings past its place (a back ease), `tilt`
	     the degrees it leans while it moves. Only place and lean move, never
	     size (CLAUDE.md, the cards). ]]
	enter = 0.55,
	leave = 0.4,
	ready = 0.55,
	overshoot = 1.1,
	tilt = 4,

	sheets = {
		MossyGlade = {
			top = "rbxassetid://106895139421394",
			bottom = "rbxassetid://90131719754233",
			picture = { x = 262, y = 372, w = 500, h = 500 },
			name = { x = 140, y = 972, w = 744, h = 96 },
			description = { x = 160, y = 1112, w = 704, h = 158 },
			button = { x = 228, y = 1308, w = 568, h = 170 },
			text = WHITE,
		},
		Thornwood = {
			top = "rbxassetid://85607428729038",
			bottom = "rbxassetid://76855273182493",
			picture = { x = 262, y = 372, w = 500, h = 500 },
			name = { x = 195, y = 925, w = 635, h = 88 },
			description = { x = 160, y = 1065, w = 704, h = 170 },
			button = { x = 192, y = 1272, w = 640, h = 176 },
			text = WHITE,
		},
		DrownedVillage = {
			top = "rbxassetid://132497473352231",
			bottom = "rbxassetid://106547135805034",
			picture = { x = 257, y = 418, w = 510, h = 510 },
			name = { x = 165, y = 978, w = 694, h = 96 },
			description = { x = 185, y = 1122, w = 654, h = 156 },
			button = { x = 228, y = 1302, w = 568, h = 186 },
			text = WHITE,
		},
		--[[ Bogheart Caverns (Codex, 2026-11-06, `sheet_bogheart_caverns_a.png`):
		     not yet approved by the owner. ]]
		BogheartCaverns = {
			top = "rbxassetid://115969921487794",
			bottom = "rbxassetid://114438065574510",
			picture = { x = 257, y = 420, w = 510, h = 510 },
			name = { x = 230, y = 975, w = 564, h = 90 },
			description = { x = 130, y = 1110, w = 764, h = 170 },
			button = { x = 200, y = 1320, w = 630, h = 150 },
			text = WHITE,
		},
		--[[ The Windswept Cliffs (Codex, 2026-11-26,
		     `sheet_windswept_cliffs_a.png`): slate and prayer flags over
		     the clouds. ]]
		WindsweptCliffs = {
			top = "rbxassetid://104430079136259",
			bottom = "rbxassetid://129014705332197",
			picture = { x = 262, y = 440, w = 500, h = 500 },
			name = { x = 260, y = 1030, w = 504, h = 90 },
			description = { x = 125, y = 1150, w = 774, h = 128 },
			button = { x = 215, y = 1320, w = 595, h = 130 },
			text = WHITE,
		},
		--[[ Frostpeak Pass (Codex, 2026-11-28,
		     `sheet_frostpeak_pass_a.png`): ice blocks under snow, the pass
		     gate in the window. ]]
		FrostpeakPass = {
			top = "rbxassetid://122761864465854",
			bottom = "rbxassetid://129196927808884",
			picture = { x = 262, y = 425, w = 500, h = 500 },
			name = { x = 215, y = 984, w = 594, h = 80 },
			description = { x = 175, y = 1145, w = 674, h = 150 },
			button = { x = 255, y = 1360, w = 510, h = 150 },
			text = WHITE,
		},
	} :: { [string]: Sheet },

	enemies = {
		-- Mossy Glade
		Charger = {
			name = "MOSS SLIME",
			description = "Hops straight at you and bumps you. Keep moving and strike between its hops!",
			picture = "rbxassetid://89089795107429",
			area = "MossyGlade",
		},
		Spitter = {
			name = "SPLITTER SPITTER",
			description = "Spits two seeds from across the room. Slip through the gap between them!",
			picture = "rbxassetid://82242476998896",
			area = "MossyGlade",
		},
		BroodSlime = {
			name = "BROOD SLIME",
			description = "Slow and tough, and it bumps hard. Four Baby Slimes burst out when it falls - back up!",
			picture = "rbxassetid://98349663930658",
			area = "MossyGlade",
		},
		BabySlime = {
			name = "BABY SLIME",
			description = "Small, quick and frail. It hops right at you - hit it before it reaches you!",
			picture = "rbxassetid://102882474449630",
			area = "MossyGlade",
		},
		-- Thornwood
		BrambleBoar = {
			name = "BRAMBLE BOAR",
			description = "Paws the ground, then charges across the room. Step out of its line!",
			picture = "rbxassetid://130240098364290",
			area = "Thornwood",
		},
		BurrThistle = {
			name = "BURR THISTLE",
			description = "Throws three burrs from anywhere in the room. Find the gaps!",
			picture = "rbxassetid://139645328652669",
			area = "Thornwood",
		},
		BrambleLurker = {
			name = "BRAMBLE LURKER",
			description = "Dives underground, then bursts up on a marked spot spraying thorns. Move!",
			picture = "rbxassetid://135528365602715",
			area = "Thornwood",
		},
		BrambleSow = {
			name = "BRAMBLE SOW",
			description = "Big and slow, it rams you up close. Three Boarlets rush out when it falls - keep away!",
			picture = "rbxassetid://136498803142994",
			area = "Thornwood",
		},
		Boarlet = {
			name = "BOARLET",
			description = "A quick piglet that runs at you and nips. Keep moving and hit it first!",
			picture = "rbxassetid://98945040362699",
			area = "Thornwood",
			spawn = true,
		},
		--[[ Drowned Village: the Hollow Fisherman opened the area alone
		     (2026-11-07); the other three came in on their Claude Design
		     models on 2026-12-06 (owner: "build the drowned village and
		     bogheart content"). ]]
		DrownedZombie = {
			name = "DROWNED ZOMBIE",
			description = "Walks you down and hits up close. It gets back up once - don't stand by the body!",
			picture = "rbxassetid://94789496316745",
			area = "DrownedVillage",
		},
		DitchEel = {
			name = "DITCH EEL",
			description = "Slides under the flooded ground, even under walls, then surfaces to bite. Keep moving!",
			picture = "rbxassetid://103799368773499",
			area = "DrownedVillage",
		},
		BellRinger = {
			name = "BELL RINGER",
			description = "Rings a mark under your feet. Keep moving before the echo strikes!",
			picture = "rbxassetid://79054509181559",
			area = "DrownedVillage",
		},
		HollowFisherman = {
			name = "HOLLOW FISHERMAN",
			description = "Casts its hook and reels you in. Dodge the line and keep your distance!",
			picture = "rbxassetid://121382456047030",
			area = "DrownedVillage",
		},
		-- Bogheart Caverns
		SporePuff = {
			name = "SPORE PUFF",
			description = "Rushes at you and bursts into poison spores. Drop it early and stay out of the cloud!",
			picture = "rbxassetid://136475916127415",
			area = "BogheartCaverns",
		},
		Glowcap = {
			name = "GLOWCAP",
			description = "Never moves, but sprays spores in a turning spiral. Walk with the gaps!",
			picture = "rbxassetid://121343854223078",
			area = "BogheartCaverns",
		},
		Shellback = {
			name = "SHELLBACK",
			description = "Slow and tough, it crushes up close. Stay back and watch for the others behind it!",
			picture = "rbxassetid://127886942453836",
			area = "BogheartCaverns",
		},
		--[[ Bogheart's fourth (2026-12-06), from the cut Sunken Marsh. ]]
		ToxicToad = {
			name = "TOXIC TOAD",
			description = "Spits poison where you stand. Don't stay in the puddles!",
			picture = "rbxassetid://101801158411008",
			area = "BogheartCaverns",
		},
		--[[ The mini bosses with their own models (2026-12-08,
		     `Config/MiniBosses`): pictures rendered from their Design
		     models. ]]
		Mossmaul = {
			name = "MOSSMAUL",
			description = "A mini boss! It rears up and slams the ground. Get out of the ring!",
			picture = "rbxassetid://123269816179524",
			area = "MossyGlade",
			miniBoss = true,
		},
		Thornhusk = {
			name = "THORNHUSK",
			description = "A mini boss! It lifts both arms and smashes a wide ring. Run out of it!",
			picture = "rbxassetid://107530310957046",
			area = "Thornwood",
			miniBoss = true,
		},
		Rowback = {
			name = "ROWBACK",
			description = "A mini boss! It snaps up close and charges from afar. Step aside!",
			picture = "rbxassetid://129126318622561",
			area = "DrownedVillage",
			miniBoss = true,
		},
		Gloomwing = {
			name = "GLOOMWING",
			description = "A mini boss! It swoops to its ring and bursts spores. Stay off the ring!",
			picture = "rbxassetid://122953329696117",
			area = "BogheartCaverns",
			miniBoss = true,
		},
		-- Windswept Cliffs
		Harpy = {
			name = "HARPY",
			description = "Flies over walls and dives where it marks the ground. Step out of the ring!",
			picture = "rbxassetid://113192385408077",
			area = "WindsweptCliffs",
		},
		GustShaman = {
			name = "GUST SHAMAN",
			description = "Its gust blows you back. Never stand with your back to the edge!",
			picture = "rbxassetid://124038757054918",
			area = "WindsweptCliffs",
		},
		CliffGoat = {
			name = "CLIFF GOAT",
			description = "Charges down a line and throws you. Dodge sideways, then hit it while it's dazed!",
			picture = "rbxassetid://80760355520627",
			area = "WindsweptCliffs",
		},
		StormRoc = {
			name = "STORM ROC",
			description = "A big storm bird. Each dive throws a fan of feathers - keep moving!",
			picture = "rbxassetid://111678427402048",
			area = "WindsweptCliffs",
		},
		-- Frostpeak Pass
		SnowSprite = {
			name = "SNOW SPRITE",
			description = "Drifts about throwing snowflakes. Each hit chills you and slows your feet - dodge them!",
			picture = "rbxassetid://101446941383888",
			area = "FrostpeakPass",
		},
		Yeti = {
			name = "YETI",
			description = "Lobs a snowball where you stand and swats up close. Step off the mark!",
			picture = "rbxassetid://114139642117372",
			area = "FrostpeakPass",
		},
		FrostGolem = {
			name = "FROST GOLEM",
			description = "Slow and heavy. Its stomp hits all round it and leaves ice - back away!",
			picture = "rbxassetid://97072833133079",
			area = "FrostpeakPass",
		},
		GlacierGolem = {
			name = "GLACIER GOLEM",
			description = "Its stomp throws ice shards every way and freezes the floor. Stay far back!",
			picture = "rbxassetid://75794516920429",
			area = "FrostpeakPass",
		},
	} :: { [string]: Enemy },
}

return table.freeze(NewEnemies)
