"""Draws the second set of 25 store thumbnails (2026-12-08), in the game's own look.

The owner on the first set (`../egg-style/`): "those are good starts, make it more in
the style of my game", "but still eye catching". Same 25 moments, redrawn as the game
looks: voxel models, each area's own arena or the lobby plaza behind them, the painted
sky, the gold lettering of the lobby signs. No rainbow words, YOU! labels or pointing
arrows. One Codex picture each (CLAUDE.md rule 9), cut to 1920 x 1080.

    python -I assets/store/game-style/thumbs.py draw 01 02 03   # or no names: all
    python -I assets/store/game-style/thumbs.py cut             # raw/ -> t<NN>-<name>.jpg
    python -I assets/store/game-style/thumbs.py sheet           # contact-sheet.jpg

The drawing, cutting and reference helpers are the first set's (`../egg-style/thumbs.py`).
"""

import importlib.util
from pathlib import Path

HERE = Path(__file__).resolve().parent
spec = importlib.util.spec_from_file_location("egg_thumbs", HERE.parent / "egg-style" / "thumbs.py")
base = importlib.util.module_from_spec(spec)
spec.loader.exec_module(base)

C, HERO, BOSS, FOREST = base.C, base.HERO, base.BOSS, base.FOREST
egg, chest, pet, enemy, card = base.egg, base.chest, base.pet, base.enemy, base.card

A = C / "arenas"
PLACE = {
    "glade": A / "area01_mossy_glade.jpg",
    "thornwood": A / "area02_thornwood.jpg",
    "village": A / "area03_drowned_village_v2.png",
    "caverns": A / "area04_bogheart_caverns_open.png",
    "cliffs": A / "area05_windswept_cliffs.jpg",
    "frostpeak": A / "area06_frostpeak_pass.jpg",
    # The lobby has no sheet: its store capture is the reference.
    "lobby": HERE.parent / "thumb-1-lobby.png",
}

HEAD = (
    "Use case: a store thumbnail for a blocky voxel action game on Roblox (a hero fights through "
    "monster arenas, hatches pets from eggs and beats bosses). Generate ONE landscape image, "
    "1536x1024. It will be cropped to 16:9, losing a strip at the top or the bottom, so keep the "
    "words, heads and feet clear of both edges, with the same sky or backdrop running on above the "
    "words and the same floor running on below the feet. It is ONE continuous picture from edge to "
    "edge: no separate band, bar, strip, border or frame anywhere, and no visible seam.\n\n"
    "STYLE: dramatic key art OF THIS GAME in the game's own voxel look, NOT a generic glossy "
    "cartoon render. Everything (characters, monsters, props, ground, trees, effects) is built from "
    "small cubes with visible voxel steps, exactly like the attached character sheets: flat matte "
    "colours, clean hard cube edges, soft simple shading, no glossy plastic, no smooth rounded "
    "surfaces, no bevels. Faces are the simple pixel faces of the sheets. The world is the game's "
    "own place (see THE PLACE): a floor of big square two-tone checkered tiles, low voxel walls and "
    "props, chunky voxel trees beyond the walls, and outdoors the game's hand-painted sky: rich "
    "blue with large soft painterly white clouds.\n\n"
    "EYE-CATCHING: a low, close hero camera (never top-down) so the main subjects are huge and "
    "fill the frame; ONE clear moment that reads at a glance when shrunk to 256 px wide; bold "
    "saturated colours, strong contrast between the subjects and what is behind them, a bright rim "
    "light on every character, round soft glows on anything magical. Effects are the game's own: "
    "arrows as bright streaks with white trails, small plus-shaped sparkles, chunky cube debris, "
    "light rays drawn in pixel steps, flat glowing red warning circles on the floor under a boss "
    "attack.\n\n"
    "LETTERING: the game's own sign lettering: big chunky rounded capitals (Fredoka One), filled "
    "warm gold at the top to orange at the bottom, with a thick dark navy outline, a thin white "
    "outer stroke and a soft dark drop shadow, tilted a few degrees, large enough to read at 256 "
    "px. The word MYTHIC is hot pink instead and LEGENDARY is bright gold. No rainbow lettering, no "
    "'YOU' labels, no pointing arrows, no exclamation-mark stickers. Write ONLY the words listed "
    "for this picture, spelled exactly, once, and nothing else: no logo, no watermark, no game "
    "HUD, no health bars, no numbers, no signs with words, no small print.\n\n"
    "REFERENCES: the attached character images are this game's own models. Copy each one EXACTLY "
    "(shapes, colours, outfit, voxel build) and pose it in the scene; do not invent other "
    "characters and do not paste the sheets, their labels or their plain backgrounds into the "
    "picture. The LAST attached image is THE PLACE, shown from above: rebuild that same place "
    "(its floor tiles, walls, props and colours) around the characters, seen from the low hero "
    "camera and stretching away behind them; never show it as a floating model or a map, and "
    "ignore any words or interface in it.\n\n"
    "THIS PICTURE: "
)

# name: (what, [references, THE PLACE last])
JOBS: dict[str, tuple[str, list[Path]]] = {
    "01-king-bloblin-chase": (
        "THE PLACE is the Mossy Glade arena: bright checkered grass, mossy stone block walls with "
        "white and yellow flowers, tree stumps, voxel trees beyond, painted blue sky. On the left "
        "the huge green slime king KING BLOBLIN (golden crown, leafy mane, glowing yellow eyes, big "
        "blocky fists) bounds after the hero, three times his height, a red warning circle glowing "
        "on the grass where he will land. On the right the RANGER hero (green hood, bow in hand) "
        "sprints away to the right looking back with a cheeky grin, cube dust at his heels. Words: "
        "'KING BLOBLIN' across the top.",
        [*BOSS["bloblin"], HERO["ranger"], PLACE["glade"]],
    ),
    "02-mythic-egg-carry": (
        "THE PLACE is the Mossy Glade arena: bright checkered grass, mossy stone block walls with "
        "flowers, voxel trees beyond, painted blue sky. In the middle the RANGER hero holds the "
        "giant MOSSY GLADE EGG (cream egg, moss, ferns, orange mushrooms, two green leaves on top) "
        "high over his head with both hands, the egg three times his size, glowing hot pink at its "
        "edges with pixel-stepped pink rays behind it and plus-shaped sparkles. Behind him on the "
        "left a pack of small green MOSS SLIMES hops after him. Words: 'MYTHIC EGG' at the top left "
        "(MYTHIC hot pink, EGG gold).",
        [egg("MossyGlade"), HERO["ranger"], enemy("moss_slime"), PLACE["glade"]],
    ),
    "03-broodmother-sneak": (
        "THE PLACE is the Thornwood arena at dusk: dark checkered grass with dirt paths, thick "
        "hedge walls laced with purple thorn vines and pink buds, gnarled voxel trees, a violet "
        "evening sky. On the right the giant spider boss the BROODMOTHER sleeps on a huge white web "
        "strung between the hedges, eyes shut, with white 'Z Z Z' letters floating up from her. On "
        "the left the ASSASSIN hero (black hood, purple mask, two daggers) tiptoes towards her with "
        "a nervous grin, lit by a violet rim light. Words: 'SHHH!' at the top left; 'Z Z Z' over "
        "the spider.",
        [*BOSS["broodmother"], HERO["assassin"], PLACE["thornwood"]],
    ),
    "04-tollcrab-block": (
        "THE PLACE is the Drowned Village arena: a floor of shallow turquoise checkered water with "
        "a stone path down the middle and a round stone well, timber houses with blue slate roofs "
        "and glowing lanterns along the walls, painted blue sky. On the left the giant hermit-crab "
        "boss OLD TOLLCRAB (orange claws, a teal bell-tower shell hung with seaweed and shells) "
        "swings one enormous claw down. On the right the WARDEN hero (silver and gold armour, red "
        "cape, big sword and shield) blocks the claw with his shield, a round golden flash at the "
        "hit, water splashing up in cubes. Words: 'BLOCK!' at the top.",
        [*BOSS["tollcrab"], HERO["warden"], PLACE["village"]],
    ),
    "05-grandmother-gulp": (
        "THE PLACE is the Bogheart Caverns arena: a dark slate cave floor of checkered tiles with "
        "patches of moss, jagged dark rock walls, tall glowing cyan mushrooms lighting everything "
        "teal. On the left the giant toad boss GRANDMOTHER GULP (purple warty skin, glowing "
        "mushrooms on her back, gold glasses) has her huge mouth wide open and her long pink tongue "
        "shooting towards the hero. On the right the ARCANIST hero (blue wizard hat and robe, long "
        "blonde hair, crystal staff) leaps back with a shocked face, her staff glowing bright blue. "
        "Words: 'DON'T GET EATEN' across the top.",
        [*BOSS["gulp"], HERO["arcanist"], PLACE["caverns"]],
    ),
    "06-tempest-roc-bridge": (
        "THE PLACE is the Windswept Cliffs arena: round grey slate platforms on tall stone spires "
        "above a sea of white clouds, joined by a wooden plank bridge with rope rails, strings of "
        "coloured flags, pale wind swirls, painted blue sky. The RANGER hero runs across the bridge "
        "towards us with arms out for balance and a scared face. Above and behind him the giant "
        "storm eagle boss the TEMPEST ROC (white, navy and gold feathers, lightning on its wings) "
        "dives at him with talons out, wings filling the sky. Words: 'DON'T FALL!' at the top left.",
        [*BOSS["roc"], HERO["ranger"], PLACE["cliffs"]],
    ),
    "07-rimeheart-roar": (
        "THE PLACE is the Frostpeak Pass arena: a floor of bright blue checkered ice with white "
        "snow banks, walls of blocky ice and snowy grey rocks, a blue-roofed wooden gate with "
        "lanterns far behind, a cold pale blue painted sky. On the left the enormous white yeti "
        "boss RIMEHEART (ice-crystal crown, blue glowing heart in his chest, gold bracers) roars "
        "with both arms raised, snow cubes flying. On the right the small WARDEN hero stands his "
        "ground with sword raised and a brave grin. Words: 'RIMEHEART' at the top.",
        [*BOSS["rimeheart"], HERO["warden"], PLACE["frostpeak"]],
    ),
    "08-aurora-drake-hatch": (
        "THE PLACE is the game's lobby plaza: pale pink and cream checkered paving with red carpet "
        "lines, a round fountain, little voxel shops with red and gold roofs, waterfalls and voxel "
        "trees behind, painted blue sky with big clouds. In the middle the FROSTPEAK EGG (pale blue "
        "ice egg with a silver band and an ice bow on top) has cracked in two and the mythic pet "
        "the AURORA DRAKE bursts out of it, glowing, in front of a big burst of hot pink "
        "pixel-stepped rays with plus-shaped sparkles and square confetti, the two shell halves "
        "flying apart. On the right the ARCANIST hero throws her arms up with a huge amazed smile. "
        "Words: 'MYTHIC!' big at the top in hot pink.",
        [pet("AuroraDrake"), egg("FrostpeakPass"), HERO["arcanist"], PLACE["lobby"]],
    ),
    "09-pick-your-class": (
        "THE PLACE is the game's lobby plaza: pale pink and cream checkered paving with red carpet "
        "lines, little voxel shops with red and gold roofs, voxel trees, painted blue sky with big "
        "clouds. The four heroes stand in a row in bold poses, big, cut at the knees: the RANGER "
        "with his bow drawn, the ARCANIST with her staff glowing, the WARDEN with sword and shield, "
        "the ASSASSIN with two daggers crossed. A soft round glow behind each in its own colour: "
        "green, blue, red, purple. Words: 'PICK YOUR CLASS!' across the top. No other words.",
        [HERO["ranger"], HERO["arcanist"], HERO["warden"], HERO["assassin"], PLACE["lobby"]],
    ),
    "10-multishot-horde": (
        "THE PLACE is the Mossy Glade arena: bright checkered grass, mossy stone block walls with "
        "flowers, voxel trees beyond, painted blue sky. On the left the RANGER hero fires his bow "
        "and a wide fan of seven arrows, each a bright golden streak with a white trail, spreads "
        "across the picture. On the right a huge crowd of small green MOSS SLIMES with worried "
        "faces, the nearest ones flashing white and bursting into cubes as the arrows hit. Words: "
        "'MULTISHOT!' at the top.",
        [HERO["ranger"], enemy("moss_slime"), card("doubleshot"), PLACE["glade"]],
    ),
    "11-pick-a-card": (
        "THE PLACE is the Mossy Glade arena, dimmed and out of focus behind. In the middle three "
        "giant upgrade cards float side by side in the game's own interface look: each a chunky "
        "rounded dark navy card with a glowing cyan edge and a darker well holding ONE big voxel "
        "icon and no words: a blazing fire arrow, a blue frost orb, a bolt of chain lightning. The "
        "middle card is bigger, tilted and shining, with a sweep of light across it. In front of "
        "them, seen from behind and small, the RANGER hero reaches up towards the middle card. "
        "Words: 'PICK 1!' at the top.",
        [card("blaze"), card("deepfreeze"), card("chainlightning"), HERO["ranger"], PLACE["glade"]],
    ),
    "12-pet-parade": (
        "THE PLACE is the game's lobby plaza: pale pink and cream checkered paving with red carpet "
        "lines, a round fountain, little voxel shops, voxel trees, painted blue sky with big "
        "clouds. The RANGER hero marches to the right with a proud grin, and behind him in a line "
        "follow four pets, each bigger than the last: the leafy MOSSLET, the GLADE FOX, the "
        "crowned SLIME PRINCE and, biggest, the mythic GLIMMERHORN with a round pink glow and "
        "plus-shaped sparkles. Words: 'COLLECT PETS!' across the top.",
        [FOREST / "12_glimmerhorn_views.png", FOREST / "10_slime_prince_views.png", FOREST / "08_glade_fox_views.png", HERO["ranger"], PLACE["lobby"]],
    ),
    "13-noob-vs-pro": (
        "THE PLACE is the Mossy Glade arena, on both halves. The picture is split down the middle "
        "by a jagged white lightning line. LEFT half, grey and washed out under a dull sky: the "
        "RANGER hero small and nervous with a tiny wooden bow, facing one small MOSS SLIME. RIGHT "
        "half, bright and golden with pixel-stepped gold rays: the same RANGER hero big and "
        "confident, his bow now golden and glowing, with the glowing mythic pet GLIMMERHORN beside "
        "him. Words: 'NOOB' in plain white with a navy outline at the top of the left half; 'PRO' "
        "in gold at the top of the right half. No other words.",
        [HERO["ranger"], FOREST / "12_glimmerhorn_views.png", enemy("moss_slime"), PLACE["glade"]],
    ),
    "14-legendary-chest": (
        "THE PLACE is the Mossy Glade arena at golden hour: checkered grass, mossy stone block "
        "walls with flowers, voxel trees beyond, a warm sky. In the middle the MOSSY GLADE CHEST "
        "stands wide open and a glowing golden bow rises out of it in front of a burst of gold "
        "pixel-stepped rays with a round golden glow and plus-shaped sparkles. On the left the "
        "RANGER hero jumps for joy with both fists up. Words: 'LEGENDARY!' at the top in bright "
        "gold.",
        [chest("MossyGlade"), HERO["ranger"], PLACE["glade"]],
    ),
    "15-surrounded": (
        "THE PLACE is the Mossy Glade arena, seen from a little above this once: its ring of flat "
        "stones with glowing blue mushrooms in the checkered grass, mossy block walls round it. In "
        "the middle of the ring the RANGER hero stands with bow drawn and a determined grin. All "
        "round him, in a full circle closing in, a crowd of monsters: green MOSS SLIMES, brown "
        "BRAMBLE BOARS and SPORE PUFFS. Words: 'SURVIVE!' at the top.",
        [HERO["ranger"], enemy("moss_slime"), enemy("bramble_boar"), enemy("spore_puff"), PLACE["glade"]],
    ),
    "16-play-with-friends": (
        "THE PLACE is the Mossy Glade arena: bright checkered grass, mossy stone block walls with "
        "flowers, voxel trees beyond, painted blue sky. In front, back to back and big, the RANGER "
        "hero with bow drawn and the WARDEN hero with sword and shield, both grinning. Behind them, "
        "towering over both, KING BLOBLIN the green slime king with his golden crown, fists "
        "raised, eyes glowing. Words: 'PLAY WITH FRIENDS!' across the top.",
        [HERO["ranger"], HERO["warden"], BOSS["bloblin"][0], PLACE["glade"]],
    ),
    "17-endless-tower": (
        "Night. A deep navy sky whose stars are small plus-shaped crosses, a round glowing moon. A "
        "tall voxel stone tower of stacked arena floors rises up the middle of the picture into "
        "the clouds; THE PLACE shows what one floor looks like, and each floor up is lit a "
        "different colour (green, violet, teal, icy blue) with monsters peeking over its walls. At "
        "the bottom the ASSASSIN hero looks up at it with a daring grin, daggers ready, rim-lit by "
        "the moon. Words: 'ENDLESS MODE' at the top left.",
        [HERO["assassin"], enemy("yeti"), enemy("harpy"), PLACE["glade"]],
    ),
    "18-six-worlds": (
        "THE PLACE is the game's lobby plaza: pale pink and cream checkered paving with red carpet "
        "lines, voxel trees and waterfalls behind, painted blue sky with big clouds. Six big square "
        "voxel stone portals stand in an arc on the paving, each with a swirling pixel-stepped "
        "vortex in its own colour showing a little world inside: a green mossy glade, a dark "
        "purple thorn wood, a flooded turquoise village, a glowing cyan mushroom cave, grey cliffs "
        "above clouds, a blue ice pass. In front, seen from behind, the RANGER hero stands with his "
        "bow looking at them. Words: 'SIX WORLDS!' across the top. No other words.",
        [HERO["ranger"], PLACE["lobby"]],
    ),
    "19-zephyr-whale": (
        "THE PLACE is the Windswept Cliffs arena: a round grey slate platform on tall stone spires "
        "above a sea of white clouds, a string of coloured flags, pale wind swirls, painted blue "
        "sky. The mythic pet the ZEPHYR WHALE, huge and glowing, flies through the sky over the "
        "platform trailing wind curls and plus-shaped sparkles. On the platform at the bottom "
        "right the RANGER hero holds the WINDSWEPT CLIFFS EGG (cream egg wrapped in white cloud "
        "curls with pale blue crystals) and points up at the whale with an amazed face. Words: "
        "'MYTHIC PET!' at the top left (MYTHIC hot pink, PET gold).",
        [pet("ZephyrWhale"), egg("WindsweptCliffs"), HERO["ranger_f"], PLACE["cliffs"]],
    ),
    "20-rimeheart-chest-nap": (
        "THE PLACE is the Frostpeak Pass arena: a floor of bright blue checkered ice with white "
        "snow banks, walls of blocky ice and snowy grey rocks, a cold pale sky. On the right the "
        "enormous white yeti boss RIMEHEART sleeps sitting up against the ice wall, snoring, with "
        "white 'Z Z Z' letters floating from him, one big hand resting beside the FROSTPEAK CHEST. "
        "On the left the ASSASSIN hero sneaks in on tiptoe reaching for the chest with a "
        "mischievous grin. Words: 'GRAB THE LOOT!' across the top; 'Z Z Z' over the yeti.",
        [BOSS["rimeheart"][0], chest("FrostpeakPass"), HERO["assassin"], PLACE["frostpeak"]],
    ),
    "21-dash-dodge": (
        "THE PLACE is the Thornwood arena at dusk: dark checkered grass with dirt paths, thick "
        "hedge walls laced with purple thorn vines and pink buds, gnarled voxel trees, a violet "
        "evening sky. Three big flat glowing red warning circles lie on the floor. The ASSASSIN "
        "hero dashes out of one of them to the right, low and fast, leaving a streak of purple "
        "cube after-images behind her, as a giant BRAMBLE BOAR crashes down into the circle she "
        "just left, throwing up cube debris. Words: 'DODGE!' at the top.",
        [HERO["assassin"], enemy("bramble_boar"), PLACE["thornwood"]],
    ),
    "22-deep-freeze": (
        "THE PLACE is the Frostpeak Pass arena: a floor of bright blue checkered ice with white "
        "snow banks, walls of blocky ice and snowy grey rocks, a cold pale blue painted sky. On "
        "the left the ARCANIST hero thrusts her crystal staff forward and a big glowing blue frost "
        "orb flies from it. On the right three YETIS mid-charge are frozen solid inside big clear "
        "ice cubes, with surprised faces. Words: 'FREEZE!' at the top.",
        [HERO["arcanist"], enemy("yeti"), card("deepfreeze"), PLACE["frostpeak"]],
    ),
    "23-warden-slam": (
        "THE PLACE is the Thornwood arena: checkered grass with dirt paths, thick hedge walls "
        "laced with purple thorn vines and pink buds, gnarled voxel trees, a warm sunset sky. In "
        "the middle the WARDEN hero lands from a jump and slams his big sword into the ground; a "
        "flat round golden shockwave ring bursts out across the floor and breaks tiles into flying "
        "cubes. All round him BRAMBLE BOARS and MOSS SLIMES are thrown high into the air, "
        "tumbling, flashing white, with dizzy faces. Words: 'SLAM!' at the top.",
        [HERO["warden"], enemy("bramble_boar"), enemy("moss_slime"), PLACE["thornwood"]],
    ),
    "24-egg-wall": (
        "THE PLACE is the game's lobby plaza: pale pink and cream checkered paving with red carpet "
        "lines, a little voxel shop with a gold roof behind, voxel trees, painted blue sky with big "
        "clouds. The game's SIX EGGS stand in a row on a low voxel stone shelf, each drawn exactly "
        "as in its reference: the mossy glade egg, the thornwood egg, the drowned village egg, the "
        "bogheart caverns egg, the windswept cliffs egg and the frostpeak egg, the last one "
        "cracking with hot pink light and pixel-stepped rays pouring out of the crack. In front on "
        "the left the ARCANIST hero (the boy wizard) rubs his chin, choosing. Words: 'WHICH EGG?' "
        "across the top.",
        [egg("MossyGlade"), egg("Thornwood"), egg("DrownedVillage"), egg("BogheartCaverns"), egg("WindsweptCliffs"), egg("FrostpeakPass"), HERO["arcanist_m"], PLACE["lobby"]],
    ),
    "25-boss-rush": (
        "THE PLACE is the Mossy Glade arena under a stormy painted sky with shafts of light. Three "
        "bosses loom side by side across the back, each huge and rim-lit in its own colour: KING "
        "BLOBLIN the green slime king (green light), OLD TOLLCRAB the bell-shell crab (teal "
        "light), and the TEMPEST ROC the storm eagle with wings spread (electric blue light). In "
        "front at the bottom middle, small and seen from behind, the RANGER hero faces them with "
        "his bow raised, a red warning circle on the grass round him. Words: 'BEAT EVERY BOSS!' "
        "across the top.",
        [BOSS["bloblin"][1], BOSS["tollcrab"][1], BOSS["roc"][1], HERO["ranger"], PLACE["glade"]],
    ),
}

base.HERE = HERE
base.RAW = HERE / "raw"
base.HEAD = HEAD
base.JOBS = JOBS

if __name__ == "__main__":
    base.main()
