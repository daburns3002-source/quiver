--!strict
--[[
	Which sound each enemy makes, and when (`Config/Sounds` names), as
	`Fx/EnemySounds` plays them from what the client already sees of a
	body. Keyed by model name, which is the enemy's `displayName`
	(`Enemies/EnemyModel`): the Mossy Glade's Charger, Spitter and Lurker
	are `MeleeCharger`, `SpreadShooter` and `Burrower` in `Balance`.

	The bosses and Thornwood came first (round 18 of the audition, the
	owner's picks 2026-10-25); round 35 (2026-11-26) gave a sound to every
	enemy that still had none: the Mossy Glade's, the Bogheart's, the Hollow
	Fisherman, the benched Lancer, and the Old Tollcrab's and Grandmother
	Gulp's moves. Round 36 (2026-11-29) gave the Heights their own: the
	Windswept Cliffs and Frostpeak Pass had opened on sounds borrowed from
	earlier areas.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Balance = require(ReplicatedStorage.Shared.Config.Balance)

local EnemySounds = {}

--[[ How fast the Old Tollcrab scuttles, for when each dash starts. ]]
local function scuttleSpeed(): number
	local boss = Balance.Enemies.OldTollcrab.boss
	local scuttle = boss and boss.scuttle
	return if scuttle then scuttle.speed else 34
end

--[[ The clip that starts each sound (`ModelClip`, set by the server: a
     boss's beats, an enemy's wind-up, a Lurker's Emerge). ]]
EnemySounds.clips = {
	SlimeKing = {
		Bounce_Windup = "boss_king_bounce_windup",
		Bounce_Launch = "boss_king_bounce_launch",
		Bounce_Land = "boss_king_bounce_slam",
		Lash_Strike = "boss_king_lash",
		Lash_Strike_L = "boss_king_lash",
		Lash_Pull = "boss_king_grab",
		Lash_Pull_L = "boss_king_grab",
		Lash_ChestBump = "boss_king_chest_bump",
		Lash_ChestBump_L = "boss_king_chest_bump",
		-- a missed lash holds its fist on the floor, spattering goo
		Lash_Hold = "boss_king_goo",
		Lash_Hold_L = "boss_king_goo",
	},
	Broodmother = {
		WebSpin_Windup = "boss_brood_web_windup",
		WebSpin_Hold = "boss_brood_web_spin",
		WebSpin_End = "boss_brood_web_break",
		ShootWeb = "boss_brood_web_shot",
		-- she only moves while her web drags someone in
		Move = "boss_brood_web_pull",
		Summon = "boss_brood_summon",
	},
	BrambleBoar = {
		["Attack wind-up"] = "enemy_boar_gore",
		Charge = "enemy_boar_charge",
	},
	--[[ The Windswept Cliffs: the Goat paws, then charges; a flyer cries
	     as its ring is marked (the Storm Roc with the Harpy's own cry,
	     deeper). ]]
	CliffGoat = {
		["Attack wind-up"] = "enemy_goat_bleat",
		Charge = "enemy_goat_charge",
	},
	Harpy = { ["Attack wind-up"] = "enemy_harpy_screech" },
	StormRoc = { ["Attack wind-up"] = "enemy_storm_roc_screech" },
	--[[ The Tempest Roc screams as it climbs into its storm, and its dive
	     is heard crossing the room. ]]
	TempestRoc = {
		Rise = "boss_roc_scream",
		Dive = "boss_roc_dive",
	},
	--[[ Rimeheart roars as an Icefall begins, and the ice breaks loose
	     overhead as his arms go up. ]]
	Rimeheart = {
		Roar = "boss_rime_roar",
		Arms_Up = "boss_rime_icefall",
	},
	BrambleLurker = {
		["Attack wind-up"] = "enemy_lurker_spray",
		Emerge = "enemy_lurker_emerge",
	},
	--[[ A fallen Sow plays Death as its Boarlets tumble out. ]]
	BrambleSowFallen = { Death = "enemy_sow_drop" },
	--[[ The Drowned Village's three and Bogheart's Toxic Toad
	     (2026-12-06), on sounds already uploaded until a round of their
	     own: the bell's ring is the Old Tollcrab's, the toad's spit the
	     Spitter's, the eel's surfacing and the zombie's rising the
	     Lurker's coming up. ]]
	BellRinger = { ["Attack wind-up"] = "boss_toll_ring" },
	ToxicToad = { ["Attack wind-up"] = "enemy_spitter_spit" },
	DitchEel = { Emerge = "enemy_lurker_emerge" },
	DrownedZombie = { Rise = "enemy_lurker_emerge" },
} :: { [string]: { [string]: string } }

--[[ A blow that lands with no wind-up to hear (`AttackAt`): a bite, a
     bash, a bump. ]]
EnemySounds.attacks = {
	BrambleSow = "enemy_sow_attack",
	Boarlet = "enemy_boarlet_bite",
	Thornling = "enemy_thornling_bite",
	Charger = "enemy_charger_bite",
	BabySlime = "enemy_baby_slime_bite",
	BroodSlime = "enemy_brood_slime_bite",
	SporePuff = "enemy_spore_puff_bite",
	Shellback = "enemy_shellback_bash",
	-- the Windswept Cliffs' flyers landing their dives
	Harpy = "enemy_harpy_dive",
	StormRoc = "enemy_storm_roc_dive",
	--[[ Frostpeak Pass (docs/FROSTPEAK-PASS.md): the Yeti's snowball
	     bursting on its mark (and its swat up close), a Golem's stomp. ]]
	Yeti = "enemy_yeti_burst",
	FrostGolem = "enemy_golem_stomp",
	GlacierGolem = "enemy_glacier_stomp",
	-- the Drowned Village's and Bogheart's (2026-12-06), borrowed
	DrownedZombie = "enemy_charger_bite",
	DitchEel = "enemy_boarlet_bite",
	BellRinger = "fx_bell_chime",
	ToxicToad = "enemy_spore_puff_bite",
	--[[ the mini bosses with their own models (2026-12-08), borrowed:
	     Mossmaul's slam, Rowback's bite, Gloomwing landing its swoop ]]
	Mossmaul = "enemy_golem_stomp",
	Thornhusk = "enemy_glacier_stomp",
	Rowback = "enemy_charger_bite",
	Gloomwing = "enemy_storm_roc_dive",
} :: { [string]: string }

--[[ A volley leaving (`ShotAt`), timed to the shots: the Burr Thistle's
     three "ptoo"s are its three burrs. ]]
EnemySounds.shots = {
	BurrThistle = "enemy_thistle_spit",
	Spitter = "enemy_spitter_spit",
	Lurker = "enemy_burrower_clods",
	Lancer = "enemy_lancer_lance",
	Glowcap = "enemy_glowcap_spores",
	HollowFisherman = "enemy_fisherman_cast",
	-- the Windswept Cliffs: the Shaman's gust, the Storm Roc's five feathers
	GustShaman = "enemy_shaman_gust",
	StormRoc = "enemy_storm_roc_feathers",
	-- Frostpeak Pass: a snowflake, the Glacier Golem's eight shards
	SnowSprite = "enemy_sprite_shot",
	GlacierGolem = "enemy_glacier_shards",
	-- Gloomwing's fan of spores as it lands
	Gloomwing = "enemy_glowcap_spores",
} :: { [string]: string }

--[[ Arriving (Targetable true) and diving (false). ]]
EnemySounds.arrive = { Thornling = "enemy_thornling_hatch" } :: { [string]: string }
EnemySounds.dive = {
	BrambleLurker = "enemy_lurker_dive",
	DitchEel = "enemy_lurker_dive",
} :: { [string]: string }

export type Tell = {
	--[[ The boss whose move shows this telegraph: it sounds only while
	     that boss is in the room. With none it sounds whoever shows it (a
	     Yeti's throw, an Icefall room's icicle). ]]
	boss: string?,
	sound: string,
	--[[ Played when the dash starts, not as its lane is drawn: the lane's
	     time less the dash's own (its length over this speed). ]]
	dashSpeed: number?,
}

--[[ What is heard from the telegraphs the server shows
     (`Remotes.EnemyTelegraph`), by kind; a kind two bosses share (a
     `SwipeHit` is the Roc's talons and Rimeheart's fist) lists both.

     The Old Tollcrab and Grandmother Gulp play no clips, so all their
     moves are heard this way. A Lane is any lash's too, so it sounds only
     with the Tollcrab in the room. Gulp's three globs leave together and
     are one sound (its `minGap`); each take lands its splat 0.75 s in, her
     `spit.flight`.

     An `IceRing` is a stomp's or a pound's ice forming: heard under the
     blow itself, whoever struck it. Rimeheart's snowball breaking on the
     wall (and through a pillar) is a `SnowBurst`, as a Yeti's landing
     is, but a Yeti's is already heard from its `AttackAt`. ]]
EnemySounds.tells = {
	TollTell = { { boss = "OldTollcrab", sound = "boss_toll_raise" } },
	TollRing = { { boss = "OldTollcrab", sound = "boss_toll_ring" } },
	EchoTell = { { boss = "OldTollcrab", sound = "boss_toll_rap" } },
	EchoStrike = { { boss = "OldTollcrab", sound = "boss_toll_echo" } },
	Lane = {
		{ boss = "OldTollcrab", sound = "boss_toll_scuttle", dashSpeed = scuttleSpeed() },
	},
	GulpGlob = { { boss = "GrandmotherGulp", sound = "boss_gulp_spit" } },
	SlimeTrail = { { boss = "GrandmotherGulp", sound = "boss_gulp_slide" } },
	GulpInhale = { { boss = "GrandmotherGulp", sound = "boss_gulp_inhale" } },
	-- the Tempest Roc: its wings beating, each bolt striking
	GustBlow = { { boss = "TempestRoc", sound = "boss_roc_gust" } },
	Bolt = { { boss = "TempestRoc", sound = "boss_roc_thunder" } },
	SwipeHit = {
		{ boss = "TempestRoc", sound = "boss_roc_swipe" },
		{ boss = "Rimeheart", sound = "boss_rime_fist" },
	},
	-- Rimeheart: his snowball leaving and breaking, his pound landing
	RollBall = { { boss = "Rimeheart", sound = "boss_rime_roll" } },
	SnowBurst = { { boss = "Rimeheart", sound = "enemy_yeti_burst" } },
	IceRing = {
		{ boss = "Rimeheart", sound = "boss_rime_pound" },
		{ sound = "fx_ice_patch" },
	},
	-- Frostpeak Pass: a Yeti's snowball thrown, an icicle landing (an
	-- Icefall room's and Rimeheart's alike)
	Lob = { { sound = "enemy_yeti_lob" } },
	Icicle = { { sound = "fx_icicle" } },
} :: { [string]: { Tell } }

--[[ The Heights' own rules, which no body shows: a Wind Tunnel's gust
     (`Remotes.WindGust`; its sound swells for `windGustPeak` seconds and
     peaks as the gust pushes, `Balance.WindGust.warn`), a fall over a
     Cliffs edge (`Remotes.PlayerFell`, heard by whoever fell) and a chill
     landing on this player (`ChilledUntil`). ]]
EnemySounds.arena = {
	windGust = "fx_wind_tunnel",
	windGustPeak = 1.5,
	edgeFall = "fx_edge_fall",
	chill = "fx_chill",
}

--[[ Seconds after a telegraph of `kind` that its sound plays: 0 but for a
     dash, which waits out the lane's warning (`duration` is the warning
     and the dash together, `length` the dash's). ]]
function EnemySounds.tellDelay(tell: Tell, duration: number, length: number?): number
	local speed = tell.dashSpeed
	if not speed or type(length) ~= "number" then
		return 0
	end
	return math.max(0, duration - length / speed)
end

return table.freeze(EnemySounds)
