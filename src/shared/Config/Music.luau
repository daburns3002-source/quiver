--!strict
--[[
	The background music (owner, 2026-10-24: "i need music playing in the
	background now"), played by `Fx/MusicFx`: one playlist for an ordinary
	room and one for a boss fight, each looping through its tracks, and one
	kept for the lobby.

	Rooms play the level theme, Hilltop (`assets/audio/music/level_theme.py`,
	picked 2026-10-24: "engaging but not overpowering"), alone so it loops
	seamlessly. The Mossy Glade theme (`glade_theme.py`, take B) is the
	lobby's (owner: "the current level music will be the lobby music so keep
	it in the game so its ready"): nothing plays the Lobby playlist until a
	lobby exists (docs/LOBBY.md). Boss fights play King Bloblin's theme
	(`boss_theme.py`, take B with the Dive intro, picked 2026-10-24): a
	battle intro once as the boss appears, like a trainer battle's (owner:
	"for every boss, i want an intro part"), then the loop. Music from other
	uploaders is left out: some is ripped from other games, which this
	project never uses (CLAUDE.md, Sounds). Swap ids here to change the music; the
	audition page saves the owner's picks for Claude to put here.
]]

--[[ `loopStart`/`loopEnd` (seconds): the track plays once from the top (a
	boss's battle intro), then loops round that region (`Sound.LoopRegion`). ]]
export type Track = {
	id: string,
	name: string,
	loopStart: number?,
	loopEnd: number?,
	--[[ A scored track's own beats, in seconds from its start. ]]
	cues: { [string]: number }?,
	ding: number?,
	--[[ Where the track sits in a sprite of several (`assets/audio/sprite.py`):
	     its start and length in seconds. It plays only that part, and its own
	     seconds count from the start. ]]
	region: { number }?,
}

--[[ The area cutscenes' sprite (`area_cutscenes_sprite_r37.mp3`): all five
	themes in one upload (rule: one sprite per batch). ]]
local AREA_SPRITE = "rbxassetid://92863994378577"

local Music = {
	--[[ Loudness under the sound effects, which carry the fight. ]]
	volume = 0.3,
	--[[ Seconds one playlist takes to fade into another. ]]
	fade = 1.5,
	--[[ The share of its volume the music keeps while there is something on
	     screen to read (owner, 2026-11-11: "have the music quiet down when
	     there is something on the screen to read"): a tutorial prompt, or a
	     NEW ENEMY! screen in the tutorial (`MusicFx.setReading`). ]]
	readDuck = 0.3,
	--[[ The intro cutscene's music (`UI/IntroCutscene`): from the top on
	     the cutscene's first frame, a quiet build into the theme's arrival
	     at `Config/Intro.revealAt` (5.0 s), then looping round its region
	     while the title waits; it fades out as BEGIN ADVENTURE starts the
	     run. The night title theme, "Moonrise" (owner's pick of four,
	     2026-11-12, for the World Tree title: "the pokemon synths still to
	     match the game but a dark souls/elden ring like tone"; the tone
	     only, the tune is ours): `title_night.py` take d, 71.5 s: the 5.0 s
	     build, then the 60 s loop from 11.0 s (after the build's tail), the
	     same region the old theme had (Soar, `title_theme.py`,
	     rbxassetid://115433438359101). An empty id is silent. ]]
	intro = {
		id = "rbxassetid://78573546600610",
		name = "Title theme (Moonrise)",
		loopStart = 11.0,
		loopEnd = 71.0,
	} :: Track,
	--[[ The story cutscene's music (`UI/StoryCutscene`, owner 2026-10-25: "it
	     needs some music"), scored to its frames by `story_theme.py` (cue times
	     from `Config/Story` as it was on 2026-10-25; the holds have since been
	     kept on its cues instead, see `cues` below), with
	     King Bloblin's yawn mixed in on f03b. From the top on the first frame,
	     once, never paused (a frame still loading keeps the one before it up).
	     `assets/audio/music/story.ogg`, 45.6 s (uploaded as
	     story_theme_upload). An empty id is silent. ]]
	story = {
		id = "rbxassetid://96540837394738",
		name = "Story (King Bloblin)",
		--[[ When the uploaded track lands each shot (its render's
		     `story_manifest.json`), and its ding as the King's eyes go small
		     (measured in the file). `Config/Story`'s holds keep the pictures
		     on these (`tests/StoryTimeline.spec`): a new render, uploaded,
		     brings new numbers here. Crumple, Rise and Breath are left out:
		     the music only holds its strings under them, and they run short
		     to pay for Steam's longer hold. ]]
		cues = {
			Sky = 0.9,
			Glade = 2.9,
			Chest = 5.9,
			Lounge = 8.5,
			Yawn = 10.2,
			Bushes = 12.0,
			Run = 14.0,
			Skid = 15.2,
			Offer = 16.9,
			Take = 18.9,
			Unroll = 20.1,
			Eyes = 21.9,
			Steam = 23.7,
			Roar = 31.2,
			Shockwave = 33.0,
			Pan = 34.8,
			Faces = 36.8,
			Ready = 38.8,
			Away = 40.3,
		},
		ding = 22.7,
	} :: Track,
	--[[ Each area cutscene's own theme (`UI/StoryCutscene.playArea`, by
	     `Config/AreaCutscenes` `area`), scored to its shots by
	     `area_cutscene_themes.py`: from the top on the cutscene's clock (its
	     `lead` of black first, as the story's), once. The room's music waits
	     under it (`MusicFx.setCutscene`). Take B, the chip voicing, for all
	     five (owner, 2026-12-08: "pick b for all"), picked on the audition page
	     that plays the finished cutscenes. An area missing here plays none. ]]
	areas = {
		Thornwood = { id = AREA_SPRITE, name = "Thornwood (B, chip)", region = { 0.0, 33.86 } },
		DrownedVillage = {
			id = AREA_SPRITE,
			name = "Drowned Village (B, chip)",
			region = { 34.3, 32.86 },
		},
		BogheartCaverns = {
			id = AREA_SPRITE,
			name = "Bogheart Caverns (B, chip)",
			region = { 67.6, 31.86 },
		},
		WindsweptCliffs = {
			id = AREA_SPRITE,
			name = "Windswept Cliffs (B, chip)",
			region = { 99.9, 29.86 },
		},
		FrostpeakPass = {
			id = AREA_SPRITE,
			name = "Frostpeak Pass (B, chip)",
			region = { 130.2, 29.56 },
		},
	} :: { [string]: Track },
	playlists = {
		Rooms = {
			-- ours, 77 s, made to loop: a lone track loops in the engine
			{ id = "rbxassetid://77887687386172", name = "Hilltop" },
		} :: { Track },
		--[[ Ready for the lobby; `MusicFx` never makes it current yet. ]]
		Lobby = {
			-- ours, 92 s, made to loop
			{ id = "rbxassetid://74156980070396", name = "Mossy Glade (B)" },
		} :: { Track },
		Boss = {
			-- ours, 87 s: a 4.7 s intro, then the 75.8 s loop from 10.74 s (after the intro's tail)
			{
				id = "rbxassetid://127708487537452",
				name = "King Bloblin (B, Dive)",
				loopStart = 10.736848,
				loopEnd = 86.526327,
			},
		} :: { Track },
	},
}

return table.freeze(Music)
