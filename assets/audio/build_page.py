"""Builds the sound audition page from a render's manifest and MP3s.

    python -I build_page.py <render_dir> <out.html> [page]

`page` is one of PAGES (default "1-2"). Picks are saved to the published
page's database, in the page's own collection (`picks` for rounds 1 and 2,
`picks3` for round 3), so Claude reads them back directly and a round's
picks never preselect another round's takes; the copy button is the
fallback.
"""
import base64
import html
import json
import os
import sys

import numpy as np
from scipy.io import wavfile

RENDER = sys.argv[1]
OUT = sys.argv[2]
PAGE = sys.argv[3] if len(sys.argv) > 3 else "1-2"
manifest = json.load(open(os.path.join(RENDER, "manifest.json")))

# sound: (title, what it is for, (gap seconds, repeats) to hear it in game rhythm)
ROUND_1_2 = [
    ("Round 1 · the three you hear most", {
        "arrow_fire": ("Arrow fire", "Every arrow the archer looses, about once a second, more with Multishot. Short and light, so it never wears on you.", (0.7, 5)),
        "enemy_hit": ("Enemy hit", "An arrow landing on an enemy. Mostly slimes, so a soft, jelly-ish impact suits them.", (0.32, 5)),
        "enemy_death": ("Enemy death", "The reward: the body bursts into a puff. Once per kill, so it can be fuller.", None),
    }),
    ("Round 2 · everything else in a fight", {
        "staff_cast": ("Staff cast", "The Arcanist's bolt leaving the staff, about every 1.4 seconds.", (1.4, 4)),
        "player_hurt": ("Player hurt", "You take a hit. It has to cut through everything else and read as bad news.", None),
        "dash": ("Dash", "The dodge roll, at most every 4 seconds.", None),
        "xp_pickup": ("XP crystal", "Each crystal you collect. Many come at once when a room clears, so it has to be tiny.", (0.06, 8)),
        "heart_pickup": ("Heart", "Picking up a heart, which heals a fifth of your health.", None),
        "level_up": ("Level up", "You levelled up and the card draft is about to open.", None),
        "card_pick": ("Card pick", "Choosing a skill card from the draft.", None),
        "gate_open": ("Exit gate opens", "The room is clear and the glowing gate opens.", None),
    }),
]

ROUND_3 = [
    ("Round 3 · new takes on everything not yet chosen", {
        "arrow_fire": ROUND_1_2[0][1]["arrow_fire"],
        "enemy_hit": ROUND_1_2[0][1]["enemy_hit"],
        "enemy_death": ROUND_1_2[0][1]["enemy_death"],
        "staff_cast": ROUND_1_2[1][1]["staff_cast"],
        "dash": ROUND_1_2[1][1]["dash"],
        "card_pick": ROUND_1_2[1][1]["card_pick"],
        "gate_open": ROUND_1_2[1][1]["gate_open"],
    }),
]

ROUND_4 = [
    ("Round 4 · the staff without its shimmer, a better poof, and new tries", {
        "staff_cast": ROUND_1_2[1][1]["staff_cast"],
        "enemy_death": ROUND_1_2[0][1]["enemy_death"],
        "arrow_fire": ROUND_1_2[0][1]["arrow_fire"],
        "gate_open": ROUND_1_2[1][1]["gate_open"],
    }),
]

ROUND_5 = [
    ("Round 5 · a new staff cast, the big poof, and the gate with its doors", {
        "staff_cast": ROUND_1_2[1][1]["staff_cast"],
        "enemy_death": ROUND_1_2[0][1]["enemy_death"],
        "gate_open": ("Exit gate opens", "The room is clear and the gate's two wooden doors swing open into the light.", None),
    }),
]

ROUND_6 = [
    ("Round 6 · your gate B in four versions, a new staff cast, a softer poof", {
        "gate_open": ROUND_5[0][1]["gate_open"],
        "staff_cast": ROUND_1_2[1][1]["staff_cast"],
        "enemy_death": ROUND_1_2[0][1]["enemy_death"],
    }),
]

ROUND_7 = [
    ("Round 7 · the staff cast from your clip, and just the pops", {
        "staff_cast": ("Staff cast", "The Arcanist's bolt, about every 1.4 seconds, cut from the clip you chose (The Audio Horizon SFX, royalty free). The longer takes overlap at that pace; the rhythm button lets you hear it.", (1.4, 4)),
        "enemy_death": ROUND_1_2[0][1]["enemy_death"],
    }),
]

ROUND_8 = [
    ("Round 8 · the Warden's greatsword", {
        "sword_swing": ("Sword swing", "The Warden's sweep and backswing: the first two blows of its combo, about once a second.", (1.0, 4)),
        "sword_slam": ("Sword slam", "The combo's third blow: the greatsword brought down overhead.", None),
    }),
]

ROUND_9 = [
    ("Round 9 · the Warden's three blows, made to your clip's shape", {
        "sword_swing": ("Blow 1 · the sweep", "Made from scratch to the clip's first swing: its swell, its fade and its falling pitch, 10% quicker. The clip's own sounds come from a game, so they can't be used.", None),
        "sword_swing_2": ("Blow 2 · the backswing", "The clip's second swing: a rise to a bright peak and back, 10% quicker.", None),
        "sword_slam": ("Blow 3 · the slam", "The clip's third: a bright whoosh straight into a heavy impact that rings out, 10% quicker.", None),
    }),
]

ROUND_10 = [
    ("Round 10 · licensed sword sounds, picked to match your clip", {
        "sword_swing": ("Blow 1 · the sweep", "Real recordings, all CC0 (public domain, free for commercial games), chosen by measuring each against your clip's first swing; A measured closest. 10% quicker, as before.", (1.0, 3)),
        "sword_swing_2": ("Blow 2 · the backswing", "The same search against the clip's second swing; A measured closest.", (1.0, 3)),
        "sword_slam": ("Blow 3 · the slam", "No single recording had the clip's whoosh-into-impact, so each is a CC0 whoosh with a CC0 impact laid in at the clip's timing; A measured closest.", None),
    }),
]

ROUND_11 = [
    ("Round 11 · new slams, to go with your blows", {
        "sword_slam": ("Blow 3 · the slam", "Every whoosh comes from the same recordings as your blow 1 and 2 picks, so the combo sounds like one sword; each lands on a different kind of impact. All CC0, 10% quicker; A measured closest to your clip.", None),
    }),
]

ROUND_12 = [
    ("Round 12 · the upgrade effects (all CC0 recordings from Freesound, licence checked on each page)", {
        "fx_blaze": ("Blaze", "An enemy catches fire from your arrow.", None),
        "fx_heal": ("Heal", "The Heal card: the potion pours over you.", None),
        "fx_overdraw": ("Overdraw", "The bow charges while you stand still, then lets loose.", None),
        "fx_blast_arrows": ("Blast Arrows", "The starburst where an arrow explodes. Can come often, so short is good.", (0.45, 4)),
        "fx_soul_chain": ("Soul Chain", "A chain snaps between linked enemies.", None),
        "fx_heavy_blade": ("Heavy Blade", "The Warden's slam, the third blow, bursts in gold.", None),
        "fx_bloodletting": ("Bloodletting", "Life drawn from a struck enemy into the Warden. Every blow, so it must stay quiet.", (0.5, 3)),
        "fx_earthbreaker": ("Earthbreaker", "The Mythic's leaping slam: sod and stone thrown up.", None),
        "fx_chain_lightning": ("Chain Lightning", "The zig-zag bolt jumping to the next enemy.", (0.3, 3)),
        "fx_meteor": ("Meteor", "The Mythic meteor whooshing down before it lands.", None),
    }),
]

ROUND_13 = [
    ("Round 13 · new takes for the five you turned down: the best CC0 recordings, and sounds designed for each", {
        "fx_blaze": ROUND_12[0][1]["fx_blaze"],
        "fx_overdraw": ROUND_12[0][1]["fx_overdraw"],
        "fx_soul_chain": ROUND_12[0][1]["fx_soul_chain"],
        "fx_heavy_blade": ROUND_12[0][1]["fx_heavy_blade"],
        "fx_earthbreaker": ROUND_12[0][1]["fx_earthbreaker"],
    }),
]

ROUND_14 = [
    ("Round 14 · every Blaze take again, from rounds 12 and 13", {
        "fx_blaze": ROUND_12[0][1]["fx_blaze"],
    }),
]

ROUND_15 = [
    ("Round 15 · the card screen's big moments, designed for them", {
        "card_mythic": ("Mythic reveal", "Plays as a face-down Mythic starts its reveal: the shake builds for a second, the card flips, the flash hits at 1.35 s and MYTHIC! lands at 1.65 s. Every take hits on the flash.", None),
        "card_legendary": ("Legendary in the hand", "Plays as a hand with a Legendary in it is dealt, when the frame turns gold.", None),
    }),
]

ROUND_16 = [
    ("Round 16 · the Mythic reveal again: builds you can hear, a harder hit, a celebration", {
        "card_mythic": ROUND_15[0][1]["card_mythic"],
    }),
]

ROUND_17 = [
    ("Round 17 · a simple attack sound for each pet (docs/PETS-FOREST.md, Attacks)", {
        "pet_mosslet": ("Mosslet · Slime Glob", "Lobs a slime blob that leaves a puddle, every 2 s. Each sound plays with the pet's attack.", None),
        "pet_babacorn": ("Babacorn · Acorn Flick", "A quick burst of three small acorn pellets.", None),
        "pet_fern_frog": ("Fern Frog · Tongue Snap", "A short, hard tongue lash that tugs small enemies in.", None),
        "pet_toadstool_tot": ("Toadstool Tot · Spore Patch", "Drops a glowing mushroom ring that heals you, every 20 s.", None),
        "pet_mossback_snail": ("Mossback Snail · Shell Guard", "Its shell flies in front of you and blocks one hit.", None),
        "pet_firefly_bun": ("Firefly Bun · Lantern Lure", "Pulls crystals in and marks an enemy to take extra damage.", None),
        "pet_stumpy": ("Stumpy · Root Snare", "Roots burst under an enemy and hold it still.", None),
        "pet_glade_fox": ("Glade Fox · Leaf Dash", "Blinks between up to three enemies, slashing each.", None),
        "pet_hootmoss": ("Hootmoss · Feather Volley", "Homing feathers fired from above, over walls.", None),
        "pet_slime_prince": ("Slime Prince · Royal Court", "Summons two mini slimes; a crown shockwave against bosses. Its takes carry gold, like its aura.", None),
        "pet_ember_wilf": ("Ember Wilf · Ember Bite", "Fire bolts that set enemies burning, and a howl.", None),
        "pet_glimmerhorn": ("Glimmerhorn · Prism Beam", "A sweeping rainbow beam that pierces and heals. Its takes sparkle, like its aura.", None),
    }),
]

ROUND_19 = [
    ("Round 19 · the Warden's new cards", {
        "fx_whirlwind": ("Whirlwind", "Every few swings the Warden spins and hits everything round him; a ring of blade-coloured cubes whirls once. Plays with the spin.", None),
        "fx_shockwave": ("Shockwave", "His slam sends a wave of earth rolling forward down a lane, cubes bursting up one after another.", None),
        "fx_battle_cry": ("Battle Cry", "Each kill stacks attack speed for a few seconds. Plays on every kill that adds a stack, so it repeats in a fast fight.", (0.6, 4)),
    }),
]

ROUND_20 = [
    ("Round 20 · the intro cutscene's music", {
        "music_title": ("Title theme", "Plays from the cutscene's first frame: quiet and building on black while DYL.DEVS PRESENTS shows (the bells are the words popping in), the hit at exactly 5 s as the title picture cuts in, then the theme, which loops while the title screen waits for BEGIN ADVENTURE. Each take is the whole file that would ship, loop and all: one upload.", None),
    }),
]

ROUND_21 = [
    ("Round 21 · the intro music, four new melodies", {
        "music_title": ("Title theme", "Four new tunes (round 20's melodies were out). Same build on black and the same hit at exactly 5 s as the picture cuts in; all four voiced like round 20's A (chip lead, flute and brass), so only the tune differs. Each is the whole file that would ship, loop and all: one upload.", None),
    }),
]

ROUND_22 = [
    ("Round 22 · the owner's eleven card picks", {
        "fx_guard_break": ("Guard Break", "The Warden's slam throws what it hits 6-12 studs back and leaves it reeling. Plays on the slam, so about every third swing in a fight.", (1.1, 3)),
        "fx_bull_rush": ("Bull Rush", "His dash becomes a charge that runs enemies down. At most every 4 seconds, like the dash itself.", None),
        "fx_blood_pact": ("Blood Pact", "Plays once, the moment he drops under half health and his blows start landing much harder. It has to read as bad news that is also good news.", None),
        "fx_vengeful_spirit": ("Vengeful Spirit", "An enemy he kills rises as a ghostly sword that fights for him for 6 seconds. Plays as it rises, so once a kill.", None),
        "fx_thornfall": ("Thornfall", "An enemy killed by an arrow plants 3-5 arrows in the ground, which fire outward a quarter-second later. Once a kill, so it repeats fast in a crowd.", (0.5, 4)),
        "fx_headhunter": ("Headhunter", "Every 10th (then 7th) shot is a guaranteed critical hit. It has to cut through a volley without becoming the loudest thing in the fight.", (0.7, 4)),
        "fx_ghost_quiver": ("Ghost Quiver", "A spectral archer behind you copies every volley at 40%. This plays *under* your own arrow sound every single shot, so it must be quiet and hollow — pick the one you would not tire of.", (0.7, 5)),
        "fx_windrunner": ("Windrunner", "Every volley banks move speed, up to three stacks. This plays only as the third stack lands, not on every volley, so it can be a small reward rather than a tick.", None),
        "fx_time_dilation": ("Time Dilation", "An orb's blast leaves a field where enemies and their shots crawl, for 2-3 seconds. Plays as the field opens.", None),
        "fx_prismatic_burst": ("Prismatic Burst", "An orb that kills bursts into six shards that seek new targets. Once a kill.", (0.6, 3)),
    }),
]

ROUND_23 = [
    ("Round 23 · the three sent back", {
        "fx_thornfall": ("Thornfall", "An enemy killed by an arrow plants 3-5 arrows in the ground, which fire outward a quarter-second later. Once a kill, so it repeats fast in a crowd. Round 22's three were all wood going into earth; these four start somewhere else each.", (0.5, 4)),
        "fx_guard_break": ("Guard Break", "The Warden's slam throws what it hits 6-12 studs back and leaves it reeling, about every third swing. Round 22's three were all a metal break; these are the push, the brittleness and a flat arcade knock.", (1.1, 3)),
        "fx_bull_rush": ("Bull Rush", "His dash becomes a charge that runs enemies down, at most every 4 seconds. Round 22's three were all a rising rush; these are the animal, the burst and the armour.", None),
    }),
]

ROUND_28 = [
    ("Round 28 · the Ranger's class cards", {
        "fx_phoenix": ("Phoenix Arrow", "Every 8th shot a firebird flies through every enemy, leaving burning ground. Plays as it leaves the bow.", None),
        "fx_arrow_rain": ("Rain of Arrows", "Every 6th shot an arrow goes up and 12 rain down on the target 0.6 s later.", None),
        "fx_sniper": ("Sniper Shot", "Stand still for 3 s and a gold sniper arrow flies through everything with your next shot.", None),
        "fx_split_shot": ("Split Shot", "An arrow that kills splits into three green splinters. Plays on every such kill.", (0.5, 3)),
        "fx_wind_gust": ("Wind Arrows", "An arrow blows an enemy shot out of the air in a puff of wind.", (0.4, 3)),
    }),
    ("Round 28 · the Arcanist's class cards", {
        "fx_black_hole": ("Black Hole · opens", "Every 7th cast a hole opens on the target and drags enemies in for 2 s.", None),
        "fx_black_hole_implode": ("Black Hole · implodes", "The hole snaps shut in a blast.", None),
        "fx_turret": ("Arcane Turret", "Every 10 s a crystal rises beside you and casts orbs for 6 s.", None),
        "fx_mana_surge": ("Mana Surge", "A kill charges your staff with a blue flare; the next orb is bigger.", (0.8, 3)),
        "fx_arcane_shield": ("Arcane Shield", "Your shield takes a hit and shatters; it comes back 10 s later.", None),
    }),
    ("Round 28 · the Warden's class cards", {
        "fx_titan_slam": ("Titan's Grip", "With the giant sword, every slam shakes the room.", (1.2, 3)),
        "fx_counter_strike": ("Counter Strike", "After you are hit, your next swing deals triple damage with a red burst and COUNTER!", None),
        "fx_shield_throw": ("Shield Throw", "Your dash throws a spinning shield that bounces between three enemies.", None),
        "fx_blade_storm": ("Blade Storm", "Every 5th swing throws your sword spinning out and back.", None),
    }),
]

ROUND_29 = [
    ("Round 29 · the four sent back, four new takes each", {
        "fx_phoenix": ("Phoenix Arrow", "Every 8th shot a firebird flies through every enemy, leaving burning ground. Plays as it leaves the bow.", None),
        "fx_sniper": ("Sniper Shot", "Stand still for 3 s and a gold sniper arrow flies through everything with your next shot.", None),
        "fx_wind_gust": ("Wind Arrows", "An arrow blows an enemy shot out of the air in a puff of wind.", (0.4, 3)),
        "fx_mana_surge": ("Mana Surge", "A kill charges your staff with a blue flare; the next orb is bigger.", (0.8, 3)),
    }),
]

ROUND_30 = [
    ("Round 30 · Phoenix Arrow, four more takes", {
        "fx_phoenix": ("Phoenix Arrow", "Every 8th shot a firebird flies through every enemy, leaving burning ground. Plays as it leaves the bow. These lean towards what you kept: the laser pew, the fwip and the swell into a shing.", None),
    }),
]

ROUND_31 = [
    ("Round 31 · Phoenix Arrow, four new directions", {
        "fx_phoenix": ("Phoenix Arrow", "Every 8th shot a firebird flies through every enemy, leaving burning ground. Plays as it leaves the bow. Four quite different ideas this time: magical, fierce, grand and retro.", None),
    }),
]

ROUND_32 = [
    ("Round 32 · Phoenix Arrow, after your reference", {
        "fx_phoenix": ("Phoenix Arrow", "Every 8th shot a firebird flies through every enemy, leaving burning ground. Plays as it leaves the bow. Like your reference, a real bird of prey's cry over real fire, cut from public-domain recordings.", None),
    }),
]

ROUND_33 = [
    ("Round 33 · the Assassin's daggers", {
        "dagger_slash": ("Slash, right hand", "The first strike of three. With the next one it plays about twice a second, so it has to be light. Today it is the Warden's swing sped up.", (0.5, 4)),
        "dagger_slash_2": ("Slash, left hand", "The second strike, from the other hand. Pick one that sits well after your first.", (0.5, 4)),
        "dagger_stab": ("Stab", "The third strike: both daggers driven in, 1.5x damage. A little weight.", None),
        "fx_shadow_dash": ("Shadow Dash", "The dash cutting through whatever it passed, every 2.5 seconds. Today it borrows the stab.", None),
    }),
    ("Round 33 · the Assassin's cards (all silent today)", {
        "fx_backstab": ("Backstab", "A strike from behind lands harder. Short: it can play several times a second.", (0.4, 3)),
        "fx_poison_trail": ("Poison Trail", "The dash leaves a cloud of poison behind.", None),
        "fx_fan_of_knives": ("Fan of Knives", "Three knives thrown in a fan, every four seconds of fighting.", None),
        "fx_death_mark": ("Death Mark", "The toughest enemy in the room is marked. Rare, so it can be fuller.", None),
        "fx_thousand_cuts": ("Thousand Cuts", "The Mythic: every ten seconds shadows cut every enemy at once.", None),
    }),
]

ROUND_34 = [
    ("Round 34 · the themed daggers' own effects (all silent today)", {
        "fx_wishing_star": ("Wishing Star (Twinkle Daggers)", "Every 5th strike a star falls on the enemy and bursts 0.35 s later. Plays as it starts to fall, so the burst in each take is timed to land with it.", None),
        "fx_spur_rowel": ("Spur Rowel (Spur Daggers)", "The double stab flings a spinning spur that hops between three enemies over about half a second.", None),
        "fx_splash_wave": ("Splash Wave (Squirt Daggers)", "Every 3rd strike a splash round the enemy that slows what it soaks.", (1.5, 3)),
        "fx_combo_counter": ("Combo Counter, one more (Token Daggers)", "Ticks on EVERY strike that lands, about twice a second, as the pixel digits count up. Has to be tiny and never wear on you.", (0.5, 8)),
        "fx_combo_break": ("Combo Counter, lost (Token Daggers)", "You took a hit and the count is gone: the digits shatter.", None),
        "fx_comet_crash": ("Comet Crash (Comet Daggers)", "A strike calls a comet that crashes on the enemy 1.5 s later; each take's crash is timed to land with it. Plays about once a second in a fight, so the wait should stay quiet.", None),
        "fx_bell_chime": ("Bell Chime (Bellchime Daggers)", "Every 6th strike a bell rings and holds the enemies near you still for a moment.", None),
        "fx_lava_burst": ("Lava Burst (Embershard Daggers)", "The double stab sends lava bursting along the ground, one burst after another for about 0.4 s.", None),
    }),
    ("Round 34 · Thornwood's two (also silent; same upload if you pick them, skip if not)", {
        "fx_thorn_burst": ("Thorn Burst", "Every 3rd volley's arrows burst into thorns where they land.", None),
        "fx_boar_rush": ("Boar Rush", "The combo's last blow shoves what it hits far back, with a ring of dust.", None),
    }),
]

ROUND_35 = [
    ("Round 35 · Thornwood's pets (all silent today)", {
        "pet_bark_hoglet": ("Bark Hoglet · Bark Charge", "A short, hard ram, every 3 s.", (3.0, 3)),
        "pet_burrball": ("Burrball · Burr Toss", "Three burrs flicked off its back, every 2.5 s.", (2.5, 3)),
        "pet_budbulb": ("Budbulb · Spore Puff", "A cloud of spores that slows, every 2 s.", (2.0, 3)),
        "pet_berry_mouse": ("Berry Mouse · Berry Cache", "Drops a berry patch that heals you, every 18 s.", None),
        "pet_thistle_mole": ("Thistle Mole · Thorn Shell", "Its shell blocks a hit and thorns burst off it.", None),
        "pet_briar_beetle": ("Briar Beetle · Chain Snare", "Roots grab one enemy, then jump to the one beside it.", None),
        "pet_berry_bat": ("Berry Bat · Blood Berry", "A bite that heals you a little, every 2.5 s.", (2.5, 3)),
        "pet_bramble_bear": ("Bramble Bear · Bramble Swipe", "One big swipe across three enemies, every 3 s.", (3.0, 3)),
        "pet_briar_lynx": ("Briar Lynx · Thorn Darts", "Four homing thorns, every 3 s.", (3.0, 3)),
        "pet_bramble_wilf_bolt": ("Bramble Wilf · thorn bolt (Legendary)", "The first half: a bolt of stacking thorns.", None),
        "pet_bramble_wilf_howl": ("Bramble Wilf · howl (Legendary)", "The second half, 0.35 s later: a howl that speeds your attacks.", None),
        "pet_thorn_princess": ("Thorn Princess · Briar Cage (Legendary)", "Two spirits fly out and a thorn cage holds an enemy, even a boss.", None),
        "pet_thornwake": ("Thornwake · The Wake (Mythic)", "A ring of thorns turns round you, shredding what comes near.", None),
    }),
    ("Round 35 · the Drowned Village's pets", {
        "pet_slate_turtle": ("Slate Turtle · Roof Huddle", "Tucks in beside you: everything hurts less for 3 s.", None),
        "pet_buoy_puffer": ("Buoy Puffer · Payback Puff", "Only when you are hurt: it puffs up and fires one big spine.", None),
        "pet_inkpot": ("Inkpot · Ink Blink", "Squirts ink in an enemy's face so it cannot aim.", None),
        "pet_tide_wilf": ("Tide Wilf · Wake Chase (Legendary)", "Foam that bites whatever wears it for moving.", None),
        "pet_abyss_jelly": ("Abyss Jelly · Deep Accord (Mythic)", "A curtain of stinging tentacles over three enemies.", None),
    }),
    ("Round 35 · Bogheart Caverns' pets", {
        "pet_cave_cricket": ("Cave Cricket · Long Chirp", "A dart at the enemy furthest away, every 2.5 s.", (2.5, 3)),
        "pet_lichen_gecko": ("Lichen Gecko · Fourth Lick", "Quick tongue nips, every 2 s. Small: it plays often.", (2.0, 4)),
        "pet_bog_beaver": ("Bog Beaver · Mud Plaster", "Plasters you in mud that soaks hits, every 15 s.", None),
        "pet_lanternfin_mote": ("Lanternfin · Glow Mote sticks", "The first half: a light sticks to an enemy.", None),
        "pet_lanternfin_burst": ("Lanternfin · Glow Mote bursts", "The second half, 1.5 s later: it bursts on the enemy and those near it.", None),
        "pet_olm": ("Olm · Tremor Snap", "A blind snap that hits harder in a crowd, every 3 s.", (3.0, 3)),
        "pet_glowcap_wilf": ("Glowcap Wilf · Spore Sneeze (Legendary)", "Sneezes a wedge of spores at the nearest enemy.", None),
        "pet_gulpling": ("Gulpling · Little Belly Flop (Legendary)", "A small leap that lands on the crowd.", None),
        "pet_prism_leviathan": ("Prism Leviathan · Prism Split (Mythic)", "A crystal bolt that breaks into three shards as it lands.", None),
    }),
    ("Round 35 · enemies with no attack sound", {
        "enemy_charger_bite": ("Charger (Mossy Glade) · bite", "Its bump when it reaches you, about once a second.", (1.0, 4)),
        "enemy_bulwark_bash": ("Bulwark (Mossy Glade) · bash", "Its heavy blow, every 1.6 s.", (1.6, 3)),
        "enemy_spitter_spit": ("Spitter (Mossy Glade) · spit", "Two orbs fired together, every 3 s.", (3.0, 3)),
        "enemy_baby_slime_bite": ("Baby Slime · nip", "The little slimes a Brood Slime splits into. Four can bite at once, so it has to be tiny.", (0.25, 4)),
        "enemy_brood_slime_bite": ("Brood Slime · bite", "The big slime's bite, every 1.3 s.", (1.3, 3)),
        "enemy_burrower_clods": ("Lurker (Mossy Glade) · clods", "It surfaces beside you and flings five clods.", None),
        "enemy_lancer_lance": ("Lancer · lance", "One fast lance down a lane. Benched today (no room has it), but ready when it returns.", None),
        "enemy_glowcap_spores": ("Glowcap (Bogheart) · spores", "Four glowing spores fired in a fan.", None),
        "enemy_spore_puff_bite": ("Spore Puff (Bogheart) · bite", "Its bite, about once a second.", (1.1, 4)),
        "enemy_shellback_bash": ("Shellback (Bogheart) · bash", "Its heavy shell bash, every 1.6 s.", (1.6, 3)),
        "enemy_fisherman_cast": ("Hollow Fisherman (Drowned) · cast", "Casts its bobber at you.", None),
    }),
    ("Round 35 · the Old Tollcrab's moves", {
        "boss_toll_raise": ("Toll · wind-up", "He raises the bell before planting it.", None),
        "boss_toll_ring": ("Toll · ring", "The bell planted and rung: a ring rolls out with one gap to step through.", None),
        "boss_toll_rap": ("Echo · rap", "He raps at you, three times; each drops a glowing ring under you.", (0.75, 3)),
        "boss_toll_echo": ("Echo · strike", "Each ring strikes a beat after its rap.", (0.75, 3)),
        "boss_toll_scuttle": ("Scuttle · dash", "Three short sideways dashes, about half a second apart.", (0.55, 3)),
    }),
    ("Round 35 · Grandmother Gulp's moves", {
        "boss_gulp_spit": ("Spore Spit", "Three globs lobbed together, landing 0.75 s later (the splat is in the take).", None),
        "boss_gulp_slide": ("Belly Slide", "She slides across the room, leaving a slime trail.", None),
        "boss_gulp_inhale": ("Big Gulp", "A 2.2 s inhale that drags you toward her mouth.", None),
    }),
]

ROUND_36 = [
    ("Round 36 · the Windswept Cliffs' enemies (all on borrowed sounds today)", {
        "enemy_harpy_screech": ("Harpy · screech", "Its cry as it marks its ring on you, 0.7 s before it dives. The Storm Roc plays your pick too, deeper.", (2.6, 3)),
        "enemy_harpy_dive": ("Harpy · dive lands", "The dive hitting its ring. The Storm Roc plays your pick too, deeper.", (2.6, 3)),
        "enemy_shaman_gust": ("Gust Shaman · gust", "Its one fast gust leaving the crook: the shot that pushes you 7 studs.", (3.0, 3)),
        "enemy_goat_bleat": ("Cliff Goat · pawing", "It paws the ground for 0.6 s while its lane is drawn.", None),
        "enemy_goat_charge": ("Cliff Goat · charge", "The charge down the lane.", None),
        "enemy_storm_roc_feathers": ("Storm Roc · feathers", "The fan of five feathers it drops as it climbs from a dive.", None),
    }),
    ("Round 36 · the Tempest Roc's moves", {
        "boss_roc_scream": ("Scream", "Below half health it screams and climbs out of reach as the storm begins.", None),
        "boss_roc_dive": ("Dive Line", "It crosses the room down its lane.", None),
        "boss_roc_gust": ("Wing Gust", "1.2 s of wing beats blowing you toward the edge.", None),
        "boss_roc_swipe": ("Talon Swipe", "The short arc in front of it landing.", None),
        "boss_roc_thunder": ("Lightning", "Each bolt striking its ring: five in a line, a ring of six together, then three that chase you.", (0.35, 5)),
    }),
    ("Round 36 · the Cliffs' own rules", {
        "fx_edge_fall": ("Edge fall", "You were pushed over an edge: plays as you are put back on the floor, 12% health lighter.", None),
        "fx_wind_tunnel": ("Wind Tunnel gust", "From 5-6 on: streaks cross the room for 1.5 s, then the gust pushes you. Each take peaks at the push.", None),
    }),
    ("Round 36 · the Cliffs' pets", {
        "pet_whistle_marmot": ("Whistle Marmot · Alarm Whistle", "Whistles at the nearest enemy, every 3 s.", (3.0, 3)),
        "pet_cliff_puffin": ("Cliff Puffin · Pebble Drop", "Drops a pebble on the nearest enemy, every 2.5 s.", (2.5, 3)),
        "pet_woolly_alpaca": ("Woolly Alpaca · Wool Wall", "A wall of wool that stops shots for 3 s, every 12 s.", None),
        "pet_gale_glider": ("Gale Glider · Updraft", "Glides down a line and lifts what it hits, every 4 s.", None),
        "pet_flagtail_panda": ("Flagtail Panda · Flag Spin", "Whirls its tail and flings three flags, every 3 s.", (3.0, 3)),
        "pet_gale_wilf": ("Gale Wilf · Glide (Legendary)", "Spreads its wings and glides through three enemies.", None),
        "pet_rocling": ("Rocling · Little Thunder (Legendary)", "Marks the toughest enemy; lightning strikes it 0.6 s later (the strike is in the take).", None),
        "pet_zephyr_whale": ("Zephyr Whale · Tailwind (Mythic)", "A broad gust from its tail blows back everything near you, every 3 s.", (3.0, 3)),
    }),
    ("Round 36 · Frostpeak Pass's enemies", {
        "enemy_sprite_shot": ("Snow Sprite · snowflake", "One snowflake lobbed at you, every 2.4 s. Several Sprites fire in a room, so it is small.", (2.4, 3)),
        "enemy_yeti_lob": ("Yeti · snowball thrown", "The big snowball leaving its hands; it lands 0.7 s later.", None),
        "enemy_yeti_burst": ("Yeti · snowball bursts", "The snowball landing on its circle. Also its swat up close, and Rimeheart's snowball breaking on the wall.", None),
        "enemy_golem_stomp": ("Frost Golem · stomp", "Its foot coming down: the ring round it turns to ice.", None),
        "enemy_glacier_stomp": ("Glacier Golem · stomp", "The elite's bigger stomp.", None),
        "enemy_glacier_shards": ("Glacier Golem · shards", "Eight ice shards flying outward as its stomp lands.", None),
    }),
    ("Round 36 · Frostpeak's own rules", {
        "fx_ice_patch": ("Ice patch", "A patch of ice forming on the floor, under a stomp's or a pound's own sound.", None),
        "fx_chill": ("Chill", "A chill landing on you: 30% slower for 2 s.", None),
        "fx_icicle": ("Icicle", "An icicle landing on its ring: three every 6 s in an Icefall room, and each of Rimeheart's fourteen.", (0.35, 5)),
    }),
    ("Round 36 · Rimeheart's moves", {
        "boss_rime_roar": ("Roar", "Below half health, and before every Icefall.", None),
        "boss_rime_roll": ("Snowball Roll", "The ball bowled down its lane, growing as it goes.", None),
        "boss_rime_pound": ("Ground Pound", "Both fists down: the 12-stud ring round him turns to ice.", None),
        "boss_rime_fist": ("Ice Fist", "His backhand landing, with a chill.", None),
        "boss_rime_icefall": ("Icefall", "His arms go up and the icicles break loose overhead.", None),
    }),
    ("Round 36 · Frostpeak's pets", {
        "pet_snow_stoat": ("Snow Stoat · Snowball Skip", "A snowball that skips on to two more enemies, every 3 s.", (3.0, 3)),
        "pet_floe_pup": ("Floe Pup · Ice Slick", "Slaps down a slick that enemies slip on, every 4 s.", None),
        "pet_snowbud": ("Snowbud · Packed Snow", "Packs the snow under you so nothing slides or shoves you, every 10 s.", None),
        "pet_tuskling": ("Tuskling · Tusk Jab", "A jab every 2 s. Small: it plays often.", (2.0, 4)),
        "pet_mini_mammoth": ("Mini Mammoth · Trunk Vacuum", "Pulls enemies together and stomps them, every 5 s.", None),
        "pet_frost_wilf": ("Frost Wilf · Snow Skid (Legendary)", "Skids a lap round the nearest enemy.", None),
        "pet_rimeling": ("Rimeling · Little Avalanche (Legendary)", "Rolls a snowball down a line that grows as it goes.", None),
        "pet_aurora_drake": ("Aurora Drake · Aurora Veil (Mythic)", "A curtain of northern light sweeps the whole room, every 4 s.", (4.0, 3)),
    }),
    ("Round 36 · footsteps, one set for each area but the Drowned Village (its water steps are recordings already on Roblox), remade lighter (each take plays six strides at your running pace, at about the level it has in the game; the game plays its three steps in turn at random)", {
        "steps_grass": ("Mossy Glade · grass", "Your own steps on the glade's lawn, in place of Roblox's own footsteps.", None),
        "steps_leaf": ("Thornwood · dry leaves", "Your steps on the wood's leaf litter.", None),
        "steps_bog": ("Bogheart Caverns · bog", "Your steps on the cavern's wet moss and mud.", None),
        "steps_stone": ("Windswept Cliffs · rock", "Your steps on the cliff top's bare rock.", None),
        "steps_snow": ("Frostpeak Pass · snow", "Your steps on the pass's packed snow.", None),
    }),
]

# page: (rounds, picks collection, sounds already chosen, shown for context)
ROUND_18 = [
    ("Round 18 · King Bloblin's attacks, two big takes each", {
        "boss_king_bounce_windup": ("Bounce · wind-up", "He squashes down before each of his three bounces.", None),
        "boss_king_bounce_launch": ("Bounce · launch", "He springs into the air.", None),
        "boss_king_bounce_slam": ("Bounce · slam", "He lands on the red circle, with the shockwave.", None),
        "boss_king_lash": ("Slime Lash · strike", "His arm whips down the lane.", None),
        "boss_king_grab": ("Slime Lash · grab and pull", "The lash catches you and drags you to him.", None),
        "boss_king_chest_bump": ("Chest bump", "The belly bounce that knocks you away at the end of a grab.", None),
        "boss_king_goo": ("Goo", "Slime goo spattered round where his lash lands.", None),
    }),
    ("Round 18 · the Broodmother's attacks, two big takes each", {
        "boss_brood_web_windup": ("Web Walker · wind-up", "She rears up and her web unfolds over her back (1.6 s).", None),
        "boss_brood_web_spin": ("Web Walker · spin", "The web turns for 6 s; this plays on a loop under it.", None),
        "boss_brood_web_break": ("Web Walker · break", "The web snaps apart and she slumps: your window to shoot.", None),
        "boss_brood_web_shot": ("Web shot", "A silk strand shot down a lane at you.", None),
        "boss_brood_web_pull": ("Web pull", "The strand catches you and reels you in.", None),
        "boss_brood_summon": ("Thornling summon", "After every second move, a clutch of three Thornlings drops round her.", None),
    }),
    ("Round 18 · Thornwood's enemies", {
        "enemy_boar_charge": ("Bramble Boar · charge", "The long charge down a line across the room.", None),
        "enemy_boar_gore": ("Bramble Boar · dash", "The short, quick dash up close.", None),
        "enemy_thistle_spit": ("Burr Thistle · spit", "Its three burrs fired in a fan, every 3 s.", (3.0, 3)),
        "enemy_sow_attack": ("Bramble Sow · bash", "Its heavy close-up attack.", None),
        "enemy_sow_drop": ("Bramble Sow · Boarlets", "As it dies, three Boarlets tumble out.", None),
        "enemy_boarlet_bite": ("Boarlet · bite", "The little piglets' nip, about once a second.", (1.0, 4)),
        "enemy_lurker_dive": ("Bramble Lurker · dive", "It sinks into the ground to travel.", None),
        "enemy_lurker_emerge": ("Bramble Lurker · emerge", "It bursts up beside you on the marked spot.", None),
        "enemy_lurker_spray": ("Bramble Lurker · thorn spray", "The fan of thorns it fires as it comes up.", None),
        "enemy_thornling_bite": ("Thornling · bite", "The spiderlings' bite, about once a second.", (1.0, 4)),
        "enemy_thornling_hatch": ("Thornling · drop in", "Each Thornling landing as the Broodmother summons it.", (0.12, 3)),
    }),
]

ROUND_37 = [
    ("Round 37 · the war cry (Battle Cry and Bellow share it)", {
        "fx_battle_cry": ("War cry", "The Warden's shout: on every kill that adds a Battle Cry stack, and with Bellow's white rings on every fifth blow. Real voices this time, in place of the horn.", (0.9, 3)),
    }),
]

ROUND_38 = [
    ("Round 38 · the war cry, cartoony this time", {
        "fx_battle_cry": ("War cry", "The Warden's shout: on every kill that adds a Battle Cry stack, and with Bellow's white rings on every fifth blow. Lighter and more fun than round 37's real screams.", (0.9, 3)),
    }),
]

ROUND_39 = [
    ("Round 39 · the war cry with no voice", {
        "fx_battle_cry": ("War cry", "The Warden's war cry: on every kill that adds a Battle Cry stack, and with Bellow's white rings on every fifth blow. No voices this time: horns, a war drum, brass, a boom and gongs.", (0.9, 3)),
    }),
]

PAGES = {
    "39": (ROUND_39, "picks39warcry", []),
    "38": (ROUND_38, "picks38warcry", []),
    "37": (ROUND_37, "picks37warcry", []),
    "36": (ROUND_36, "picks36heights", []),
    "35": (ROUND_35, "picks35attacks", []),
    "34":(ROUND_34, "picks34daggers", []),
    "33": (ROUND_33, "picks33assassin", []),
    "32": (ROUND_32, "picks32cards", ["Rain of Arrows B", "Split Shot A", "Sniper Shot A (29)", "Wind Arrows A (29)", "Black Hole A", "Black Hole implode A", "Arcane Turret C", "Mana Surge B (29)", "Arcane Shield A", "Titan's Grip A", "Counter Strike A", "Shield Throw C", "Blade Storm A"]),
    "31": (ROUND_31, "picks31cards", ["Rain of Arrows B", "Split Shot A", "Sniper Shot A (29)", "Wind Arrows A (29)", "Black Hole A", "Black Hole implode A", "Arcane Turret C", "Mana Surge B (29)", "Arcane Shield A", "Titan's Grip A", "Counter Strike A", "Shield Throw C", "Blade Storm A"]),
    "30": (ROUND_30, "picks30cards", ["Rain of Arrows B", "Split Shot A", "Sniper Shot A (29)", "Wind Arrows A (29)", "Black Hole A", "Black Hole implode A", "Arcane Turret C", "Mana Surge B (29)", "Arcane Shield A", "Titan's Grip A", "Counter Strike A", "Shield Throw C", "Blade Storm A"]),
    "29": (ROUND_29, "picks29cards", ["Rain of Arrows B", "Split Shot A", "Black Hole A", "Black Hole implode A", "Arcane Turret C", "Arcane Shield A", "Titan's Grip A", "Counter Strike A", "Shield Throw C", "Blade Storm A"]),
    "28": (ROUND_28, "picks28cards", []),
    "23": (ROUND_23, "picks23", ["Blood Pact A", "Ghost Quiver A", "Headhunter C", "Prismatic Burst B", "Time Dilation A", "Vengeful Spirit A", "Windrunner C"]),
    "22": (ROUND_22, "picks22", []),
    "21": (ROUND_21, "picks21", []),
    "20": (ROUND_20, "picks20", []),
    "19": (ROUND_19, "picks19", []),
    "18": (ROUND_18, "picks18", []),
    "17": (ROUND_17, "picks17", []),
    "16": (ROUND_16, "picks16", ["All ten upgrade effects", "Legendary in the hand A"]),
    "15": (ROUND_15, "picks15", ["All ten upgrade effects (Blaze C)"]),
    "14": (ROUND_14, "picks14", ["Heal", "Blast Arrows", "Bloodletting", "Chain Lightning", "Meteor", "Overdraw", "Heavy Blade", "Earthbreaker", "Soul Chain (an octave lower)"]),
    "13": (ROUND_13, "picks13", ["Heal (quieter, lower)", "Blast Arrows B", "Bloodletting D", "Chain Lightning C", "Meteor A"]),
    "12": (ROUND_12, "picks12", []),
    "1-2": (ROUND_1_2, "picks", []),
    "3": (ROUND_3, "picks3", ["Player hurt A", "XP crystal D", "Heart D", "Level up A"]),
    "11": (ROUND_11, "picks11", ["Player hurt", "XP crystal", "Heart", "Level up", "Enemy hit", "Dash", "Card pick", "Arrow fire", "Staff cast", "Enemy death", "Gate", "Blow 1 (10 C)", "Blow 2 (10 D)"]),
    "10": (ROUND_10, "picks10", ["Player hurt", "XP crystal", "Heart", "Level up", "Enemy hit", "Dash", "Card pick", "Arrow fire", "Staff cast", "Enemy death", "Gate"]),
    "9": (ROUND_9, "picks9", ["Player hurt", "XP crystal", "Heart", "Level up", "Enemy hit", "Dash", "Card pick", "Arrow fire", "Staff cast", "Enemy death", "Gate"]),
    "8": (ROUND_8, "picks8", ["Player hurt", "XP crystal", "Heart", "Level up", "Enemy hit", "Dash", "Card pick", "Arrow fire", "Staff cast", "Enemy death", "Gate (round 6 B)"]),
    "7": (ROUND_7, "picks7", ["Player hurt", "XP crystal", "Heart", "Level up", "Enemy hit", "Dash", "Card pick", "Arrow fire"]),
    "6": (ROUND_6, "picks6", ["Player hurt", "XP crystal", "Heart", "Level up", "Enemy hit", "Dash", "Card pick", "Arrow fire"]),
    "5": (ROUND_5, "picks5", ["Player hurt", "XP crystal", "Heart", "Level up", "Enemy hit", "Dash", "Card pick", "Arrow fire"]),
    "4": (ROUND_4, "picks4", ["Player hurt", "XP crystal", "Heart", "Level up", "Enemy hit", "Dash", "Card pick"]),
}
ROUNDS, COLLECTION, CHOSEN = PAGES[PAGE]


def wave_path(wav, width=240, height=44):
    sr, x = wavfile.read(wav)
    x = x.astype(float) / 32767
    step = max(1, len(x) // width)
    peaks = [np.abs(x[i * step:(i + 1) * step]).max() if i * step < len(x) else 0 for i in range(width)]
    top = " ".join(f"{i},{height / 2 - p * height / 2:.1f}" for i, p in enumerate(peaks))
    bot = " ".join(f"{i},{height / 2 + p * height / 2:.1f}" for i, p in reversed(list(enumerate(peaks))))
    return f'<svg class="wave" viewBox="0 0 {width} {height}" preserveAspectRatio="none" aria-hidden="true"><polygon points="{top} {bot}"/></svg>'


blocks = []
data = {}
names = {}
for round_title, sounds in ROUNDS:
    sections = []
    for key, (title, blurb, rhythm) in sounds.items():
        names[key] = title
        rows = []
        for v in manifest[key]:
            sid = f"{key}_{v['variant']}"
            data[sid] = base64.b64encode(open(os.path.join(RENDER, sid + ".mp3"), "rb").read()).decode()
            rep = (
                f'<button class="rep" type="button" data-play="{sid}" data-repeat="{rhythm[1]}" data-gap="{rhythm[0]}">×{rhythm[1]} in game rhythm</button>'
                if rhythm else ""
            )
            rows.append(f"""<li class="opt">
  <button class="play" type="button" data-play="{sid}" aria-label="Play {title} {v['variant'].upper()}"><span class="tri"></span></button>
  <div class="meta">
    <div class="top"><b>{v['variant'].upper()}</b><span class="ms">{v['ms']} ms</span></div>
    <p>{html.escape(v['note'])}</p>
    {wave_path(os.path.join(RENDER, sid + '.wav'))}
  </div>
  <div class="acts">{rep}<label class="pick"><input type="radio" name="{key}" value="{v['variant'].upper()}" id="pick-{sid}"><span>Pick</span></label></div>
</li>""")
        sections.append(f"""<section>
  <header><h2>{title}</h2><p>{html.escape(blurb)}</p></header>
  <ol class="opts">{"".join(rows)}</ol>
</section>""")
    blocks.append(f'<p class="round">{html.escape(round_title)}</p>' + "".join(sections))

here = os.path.dirname(os.path.abspath(__file__))
css = open(os.path.join(here, "page.css"), encoding="utf-8").read()
js = open(os.path.join(here, "page.js"), encoding="utf-8").read()
page = f"""<title>Arrowborne Sound Audition</title>
<meta name="claude:viewport-fit-sides" content="cover">
<link rel="preconnect" href="https://fonts.googleapis.com"><link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Luckiest+Guy&family=Fredoka:wght@400;500;600&display=swap">
<style>{css}</style>
<main class="wrap">
  <header class="top-head">
    <h1>Sound Audition</h1>
    <p class="intro">Tap a take to hear it and pick a favourite in each group. Your picks save as you go, and I read them from here, so there is nothing to send. Notes like "C but punchier" are still welcome in chat.</p>
    {f'<p class="chosen-list">Already chosen and going in: {html.escape(", ".join(CHOSEN))}.</p>' if CHOSEN else ""}
    <p class="saved" id="saved" hidden></p>
  </header>
  {"".join(blocks)}
  <footer class="picks">
    <p id="summary">No picks yet.</p>
    <button type="button" id="copy">Copy my picks</button>
  </footer>
</main>
<script>const SOUNDS = {json.dumps(data)}; const NAMES = {json.dumps(names)}; const COLLECTION = {json.dumps(COLLECTION)};</script>
<script>{js}</script>"""
open(OUT, "w", encoding="utf-8").write(page)
print(len(page) // 1024, "KB")
