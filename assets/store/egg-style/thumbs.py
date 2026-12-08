"""Draws the 25 store thumbnails of 2026-12-08 (owner: "i need 25 thumbnails made
in the style of steal an egg", "codex"), one Codex picture each (CLAUDE.md rule 9),
and cuts each to 1920 x 1080.

The look asked for is the bright simulator thumbnail: one big moment, the hero
tagged YOU! with a red arrow, a giant creature, rainbow name lettering, a plain
bright backdrop. Every hero, boss, pet, egg and chest is the game's own, drawn
from its sheet (attached with -i); nothing of another game's is copied.

    python -I assets/store/egg-style/thumbs.py draw 01 02 03   # or no names: all
    python -I assets/store/egg-style/thumbs.py cut             # raw/ -> t<NN>-<name>.jpg
    python -I assets/store/egg-style/thumbs.py sheet           # contact-sheet.jpg

Codex's sandbox cannot write here: its picture lands in
~/.codex/generated_images/<session>/ and is copied to raw/.
"""

import re
import shutil
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

HERE = Path(__file__).resolve().parent
ASSETS = HERE.parent.parent
RAW = HERE / "raw"
GENERATED = Path.home() / ".codex" / "generated_images"
WORKERS = 3
SQUASH = 0.94

C = ASSETS / "concepts" / "blocky"
U = ASSETS / "ui"

def players() -> Path:
    """The hero sheets are not in git: in a worktree they are read from the main checkout."""
    here = C / "players"
    if (here / "ranger_male.png").exists():
        return here
    common = subprocess.run(
        ["git", "rev-parse", "--path-format=absolute", "--git-common-dir"],
        capture_output=True, text=True, cwd=HERE,
    ).stdout.strip()
    return Path(common).parent / "assets" / "concepts" / "blocky" / "players"


P = players()
HERO = {
    "ranger": P / "ranger_male.png",
    "ranger_f": P / "ranger_female.png",
    "arcanist": P / "arcanist_female.png",
    "arcanist_m": P / "arcanist_male.png",
    "warden": P / "warden_male.png",
    "assassin": P / "assassin_female.png",
}
BOSS = {
    "bloblin": [C / "boss01_king_bloblin_views.png", C / "boss_icons" / "boss01_king_bloblin_raw.png"],
    "broodmother": [C / "boss_icons" / "boss02_broodmother_raw.png", C / "broodmother_web_walker_concept.png"],
    "tollcrab": [C / "boss05_old_tollcrab_views.png", C / "boss_icons" / "boss03_old_tollcrab_raw.png"],
    "gulp": [C / "boss06_grandmother_gulp_views.png", C / "boss_icons" / "boss04_grandmother_gulp_raw.png"],
    "roc": [C / "windswept" / "boss07_tempest_roc_views.png", C / "boss_icons" / "boss05_tempest_roc_raw.png"],
    "rimeheart": [C / "frostpeak" / "boss08_rimeheart_views.png", C / "boss_icons" / "boss06_rimeheart_raw.png"],
}


def egg(area: str) -> Path:
    return U / "reveal" / "design" / f"egg_{area}.png"


def chest(area: str) -> Path:
    return U / "reveal" / "design" / f"chest_{area}.png"


def pet(name: str) -> Path:
    return U / "pets" / "icons" / f"{name}.png"


def enemy(name: str) -> Path:
    return U / "new_enemy" / "art" / f"{name}.png"


def card(name: str) -> Path:
    return U / "glow_toy_cards" / "icons_transparent" / f"{name}.png"


FOREST = C / "pets" / "forest"

HEAD = (
    "Use case: a store thumbnail for a children's blocky voxel action game on Roblox (an archer "
    "hero fights through rooms of monsters, hatches pets from eggs and beats bosses). Generate ONE "
    "landscape image, 1536x1024. It will be cropped to 16:9, so keep EVERYTHING that matters "
    "(characters, words, arrows) inside the middle band and leave the top 12% and the bottom 12% as "
    "plain sky and plain ground only: no words, heads, feet or arrows there.\n\n"
    "STYLE: the bright, clean 'simulator thumbnail' look. A glossy 3D render of chunky BLOCKY "
    "characters built from cubes and boxes (blocky toy bodies, square heads, box hands, big simple "
    "cartoon faces with strong expressions), soft studio light with a bright rim light, very "
    "saturated candy colours, crisp and uncluttered. A SIMPLE backdrop: flat ground meeting a "
    "bright gradient sky at a soft horizon, at most a few simple blocky props. ONE clear moment "
    "with two or three big subjects that reads at a glance when shrunk to 256 px wide. Big subjects "
    "fill the frame. Sparkles are small plus-shaped crosses, glows are round.\n\n"
    "LETTERING: big chunky rounded cartoon capitals (like Fredoka One), slightly tilted, each word "
    "with a thick dark outline and a white outer stroke so it reads like a sticker. A 'YOU!' label "
    "is white with a black outline and has a thick curved RED arrow with a white stroke pointing "
    "at the hero. Alert marks are two fat red exclamation marks with a white stroke. Rainbow words "
    "use a smooth red-orange-yellow-green-blue-purple gradient across the letters. Write ONLY the "
    "words listed for this picture, spelled exactly, and nothing else: no logo, no watermark, no "
    "game UI, no numbers, no small print.\n\n"
    "CHARACTERS: the attached reference images are this game's own characters. Copy each one "
    "EXACTLY (shapes, colours, outfit, details) and redraw it as a posed 3D blocky model in this "
    "scene; do not invent other characters and do not paste the reference sheets, their labels or "
    "their magenta backgrounds into the picture.\n\n"
    "THIS PICTURE: "
)

# name: (what, [references])
JOBS: dict[str, tuple[str, list[Path]]] = {
    "01-king-bloblin-chase": (
        "A sunny green meadow under a bright blue sky. On the left the huge green slime king KING "
        "BLOBLIN (golden crown, leafy mane, angry yellow eyes, big blocky fists) bounds after the "
        "hero, far bigger than him. On the right the RANGER hero (green hood, bow in hand) sprints "
        "away to the right looking back with a cheeky grin. Words: 'YOU!' with its red arrow on the "
        "hero; red '!!' beside the king; rainbow 'KING BLOBLIN' across the top left.",
        [*BOSS["bloblin"], HERO["ranger"]],
    ),
    "02-mythic-egg-carry": (
        "A sunny green meadow under a bright blue sky. In the middle the RANGER hero holds the giant "
        "MOSSY GLADE EGG (cream egg, moss, ferns, orange mushrooms, two green leaves on top) high "
        "over his head with both hands, the egg three times his size and glowing with round golden "
        "light and plus-shaped sparkles. Behind him on the left a pack of small green MOSS SLIMES "
        "chases him. Words: rainbow 'MYTHIC EGG' at the top left; a thick curved red arrow pointing "
        "at the egg; red '!!' over the slimes.",
        [egg("MossyGlade"), HERO["ranger"], enemy("moss_slime")],
    ),
    "03-broodmother-sneak": (
        "A dark purple thorn forest floor with a huge white spider web behind, lit violet. On the "
        "right the giant spider boss the BROODMOTHER sleeps on her web, eyes shut, with blue 'Z Z Z' "
        "letters floating up from her. On the left the ASSASSIN hero (black hood, purple mask, two "
        "daggers) tiptoes towards her on the tips of her feet with a nervous grin. Words: 'YOU!' "
        "with its red arrow on the hero; 'Z Z Z' over the spider; rainbow 'SHHH!' at the top left.",
        [*BOSS["broodmother"], HERO["assassin"]],
    ),
    "04-tollcrab-block": (
        "A flooded village street in shallow turquoise water under a bright sky, a few sunken "
        "blocky house roofs far behind. On the left the giant hermit-crab boss OLD TOLLCRAB (orange "
        "claws, a teal bell-tower shell hung with seaweed and shells) swings one enormous claw "
        "down. On the right the WARDEN hero (silver and gold armour, red cape, big sword and "
        "shield) blocks the claw with his shield, sparks flying, water splashing in cubes. Words: "
        "'YOU!' with its red arrow on the hero; rainbow 'BLOCK!' at the top; red '!!' at the claw.",
        [*BOSS["tollcrab"], HERO["warden"]],
    ),
    "05-grandmother-gulp": (
        "A glowing purple mushroom cave with a bright teal backdrop. On the left the giant toad "
        "boss GRANDMOTHER GULP (purple warty skin, glowing mushrooms on her back, gold glasses) has "
        "her huge mouth wide open and her long pink tongue shooting towards the hero. On the right "
        "the ARCANIST hero (blue wizard hat and robe, long blonde hair, crystal staff) leaps back "
        "with a shocked face, her staff glowing. Words: 'YOU!' with its red arrow on the hero; red "
        "'!!' over the hero; rainbow 'DON'T GET EATEN' across the top.",
        [*BOSS["gulp"], HERO["arcanist"]],
    ),
    "06-tempest-roc-bridge": (
        "High slate cliffs above a sea of white clouds, bright blue sky. A narrow wooden plank "
        "bridge crosses a gap. The RANGER hero runs across the bridge with arms out for balance and "
        "a scared face. Above and behind him the giant storm eagle boss the TEMPEST ROC (white, "
        "navy and gold feathers, lightning on its wings) dives at him with talons out. Words: "
        "'YOU!' with its red arrow on the hero; red '!!' beside the roc; rainbow 'DON'T FALL!' at "
        "the top left.",
        [*BOSS["roc"], HERO["ranger"]],
    ),
    "07-rimeheart-roar": (
        "A bright snowy mountain pass with pale blue ice crystals, light blue sky. On the left the "
        "enormous white yeti boss RIMEHEART (ice-crystal crown, blue glowing heart in his chest, "
        "gold bracers) roars with both arms raised, snow cubes flying. On the right the small "
        "WARDEN hero stands his ground with sword raised and a brave grin. Words: 'YOU!' with its "
        "red arrow on the hero; rainbow 'RIMEHEART' at the top; red '!!' by the boss.",
        [*BOSS["rimeheart"], HERO["warden"]],
    ),
    "08-aurora-drake-hatch": (
        "A bright snowy ground with a deep blue starry sky. In the middle the FROSTPEAK EGG (pale "
        "blue ice egg with a silver band and an ice bow on top) has cracked in two and the mythic "
        "pet the AURORA DRAKE bursts out of it, glowing, with round rays of pink, green and blue "
        "light and plus-shaped sparkles, the two shell halves flying apart. On the right the "
        "ARCANIST hero throws her arms up with a huge amazed smile. Words: rainbow 'MYTHIC!' big "
        "at the top; 'YOU!' with its red arrow on the hero.",
        [pet("AuroraDrake"), egg("FrostpeakPass"), HERO["arcanist"]],
    ),
    "09-pick-your-class": (
        "A bright sky-blue backdrop with a round sunburst. The four heroes stand in a row in bold "
        "poses, big, cut at the knees: the RANGER with his bow drawn, the ARCANIST with her staff "
        "glowing, the WARDEN with sword and shield, the ASSASSIN with two daggers crossed. A soft "
        "round glow behind each in its own colour: green, blue, red, purple. Words: rainbow 'PICK "
        "YOUR CLASS!' across the top. No other words.",
        [HERO["ranger"], HERO["arcanist"], HERO["warden"], HERO["assassin"]],
    ),
    "10-multishot-horde": (
        "A sunny green meadow under a bright blue sky. On the left the RANGER hero fires his bow "
        "and a wide fan of seven glowing golden arrows spreads across the picture. On the right a "
        "huge crowd of small green MOSS SLIMES with worried faces, the nearest ones popping into "
        "cubes as the arrows hit. Words: rainbow 'MULTISHOT!' at the top; 'YOU!' with its red arrow "
        "on the hero.",
        [HERO["ranger"], enemy("moss_slime"), card("doubleshot")],
    ),
    "11-pick-a-card": (
        "A bright purple-to-blue backdrop with round light rays. In the middle three giant glowing "
        "upgrade cards float side by side, each a chunky rounded card with a thick dark navy rim "
        "and ONE big voxel icon and no words: a blazing fire arrow, a blue frost orb, a bolt of "
        "chain lightning. In front of them, seen from behind and small, the RANGER hero reaches up "
        "towards the middle card. Words: rainbow 'PICK 1!' at the top; a thick curved red arrow "
        "pointing at the middle card.",
        [card("blaze"), card("chainlightning"), card("deepfreeze"), HERO["ranger"]],
    ),
    "12-pet-parade": (
        "A sunny green meadow under a bright blue sky. The RANGER hero marches to the right with a "
        "proud grin, and behind him in a line follow four pets, each bigger than the last: the "
        "leafy MOSSLET, the GLADE FOX, the crowned SLIME PRINCE and, biggest and glowing, the "
        "mythic GLIMMERHORN. Words: rainbow 'COLLECT PETS!' across the top; a thick curved red "
        "arrow pointing at the Glimmerhorn.",
        [FOREST / "12_glimmerhorn_views.png", FOREST / "10_slime_prince_views.png", FOREST / "08_glade_fox_views.png", HERO["ranger"]],
    ),
    "13-noob-vs-pro": (
        "The picture is split down the middle by a jagged white lightning line. LEFT half, dull "
        "grey-blue backdrop: the RANGER hero small and nervous in plain clothes with a tiny wooden "
        "bow, facing one small MOSS SLIME. RIGHT half, bright gold backdrop with round rays: the "
        "same RANGER hero big and confident, his bow now golden and glowing, with the glowing "
        "mythic pet GLIMMERHORN beside him. Words: white 'NOOB' at the top of the left half; "
        "rainbow 'PRO' at the top of the right half. No other words.",
        [HERO["ranger"], FOREST / "12_glimmerhorn_views.png", enemy("moss_slime")],
    ),
    "14-legendary-chest": (
        "A bright orange-to-yellow backdrop with round light rays. In the middle the MOSSY GLADE "
        "CHEST stands wide open and a glowing golden bow rises out of it in a burst of round golden "
        "light and plus-shaped sparkles. On the left the RANGER hero jumps for joy with both fists "
        "up. Words: rainbow 'LEGENDARY!' at the top; 'YOU!' with its red arrow on the hero.",
        [chest("MossyGlade"), HERO["ranger"]],
    ),
    "15-surrounded": (
        "Seen a little from above, a round mossy stone arena floor in a sunny glade. In the middle "
        "the RANGER hero stands with bow drawn, sweating, with a determined grin. All round him, "
        "in a full ring closing in, a crowd of monsters: green MOSS SLIMES, brown BRAMBLE BOARS and "
        "SPORE PUFFS. Words: rainbow 'SURVIVE!' at the top; 'YOU!' with its red arrow on the hero; "
        "red '!!' over the hero.",
        [HERO["ranger"], enemy("moss_slime"), enemy("bramble_boar"), enemy("spore_puff")],
    ),
    "16-play-with-friends": (
        "A sunny green meadow under a bright blue sky. In front, back to back and big, the RANGER "
        "hero with bow drawn and the WARDEN hero with sword and shield, both grinning. Behind them, "
        "towering over both, KING BLOBLIN the green slime king with his golden crown, fists "
        "raised. Words: rainbow 'PLAY WITH FRIENDS!' across the top; red '!!' beside the king.",
        [HERO["ranger"], HERO["warden"], BOSS["bloblin"][0]],
    ),
    "17-endless-tower": (
        "A night-blue starry backdrop with a round glowing moon. A tall blocky stone tower of "
        "stacked arena floors rises up the middle of the picture into the clouds, each floor lit a "
        "different colour, monsters peeking out of the floors. At the bottom the ASSASSIN hero "
        "looks up at it with a daring grin, daggers ready. Words: rainbow 'ENDLESS MODE' at the top "
        "left; 'YOU!' with its red arrow on the hero; a thick red arrow pointing up the tower.",
        [HERO["assassin"], enemy("yeti"), enemy("harpy")],
    ),
    "18-six-worlds": (
        "A bright sky backdrop with soft clouds. Six big round stone portals stand in an arc, each "
        "showing a different little world inside its swirling vortex: a green mossy glade, a dark "
        "purple thorn wood, a flooded turquoise village, a glowing mushroom cave, grey cliffs above "
        "clouds, a snowy ice pass. In front, small and seen from behind, the RANGER hero stands "
        "with his bow looking at them. Words: rainbow 'SIX WORLDS!' across the top. No other words.",
        [HERO["ranger"]],
    ),
    "19-zephyr-whale": (
        "High above a sea of white clouds, bright blue sky, a slate cliff edge at the bottom "
        "right. The mythic pet the ZEPHYR WHALE, huge and glowing, flies through the sky trailing "
        "wind curls and plus-shaped sparkles. On the cliff the RANGER hero holds the WINDSWEPT "
        "CLIFFS EGG (cream egg wrapped in white cloud curls with pale blue crystals) and points up "
        "at the whale with an amazed face. Words: rainbow 'MYTHIC PET!' at the top left; a thick "
        "curved red arrow pointing at the whale.",
        [pet("ZephyrWhale"), egg("WindsweptCliffs"), HERO["ranger_f"]],
    ),
    "20-rimeheart-chest-nap": (
        "A bright snowy ice cave with pale blue crystals. On the right the enormous white yeti boss "
        "RIMEHEART sleeps sitting up, snoring, with blue 'Z Z Z' letters floating from him, one big "
        "hand resting beside the FROSTPEAK CHEST. On the left the ASSASSIN hero sneaks in on tiptoe "
        "reaching for the chest with a mischievous grin. Words: 'YOU!' with its red arrow on the "
        "hero; 'Z Z Z' over the yeti; rainbow 'GRAB THE LOOT!' across the top.",
        [BOSS["rimeheart"][0], chest("FrostpeakPass"), HERO["assassin"]],
    ),
    "21-dash-dodge": (
        "A dark purple thorn forest arena floor, lit magenta and violet. Three big glowing red "
        "warning circles are painted on the floor. The ASSASSIN hero dashes out of one of them to "
        "the right, low and fast, leaving a streak of purple cube after-images behind her, as a "
        "giant BRAMBLE BOAR crashes down into the circle she just left. Words: rainbow 'DODGE!' at "
        "the top; 'YOU!' with its red arrow on the hero; red '!!' in the circle.",
        [HERO["assassin"], enemy("bramble_boar")],
    ),
    "22-deep-freeze": (
        "A bright snowy mountain pass, light blue sky. On the left the ARCANIST hero thrusts her "
        "crystal staff forward and a big glowing blue frost orb flies from it. On the right three "
        "YETIS mid-charge are frozen solid inside big clear ice cubes, with surprised faces. "
        "Words: rainbow 'FREEZE!' at the top; 'YOU!' with its red arrow on the hero.",
        [HERO["arcanist"], enemy("yeti"), card("deepfreeze")],
    ),
    "23-warden-slam": (
        "A sunny arena of cracked stone under a bright orange sunset sky. In the middle the WARDEN "
        "hero lands from a jump and slams his big sword into the ground; a round golden shockwave "
        "ring bursts out and cracks the floor into flying cubes. All round him BRAMBLE BOARS and "
        "MOSS SLIMES are thrown high into the air, tumbling, with dizzy faces. Words: rainbow "
        "'SLAM!' at the top; 'YOU!' with its red arrow on the hero.",
        [HERO["warden"], enemy("bramble_boar"), enemy("moss_slime")],
    ),
    "24-egg-wall": (
        "A bright pink-to-yellow backdrop with round light rays. The game's SIX EGGS stand in a "
        "row on a low stone shelf, each drawn exactly as in its reference: the mossy glade egg, "
        "the thornwood egg, the drowned village egg, the bogheart caverns egg, the windswept "
        "cliffs egg and the frostpeak egg, the last one cracking with rainbow light pouring out of "
        "the crack. In front on the left the ARCANIST hero (the boy wizard) rubs his chin, "
        "choosing. Words: rainbow 'WHICH EGG?' across the top; a thick curved red arrow pointing at "
        "the cracking egg.",
        [egg("MossyGlade"), egg("Thornwood"), egg("DrownedVillage"), egg("BogheartCaverns"), egg("WindsweptCliffs"), egg("FrostpeakPass"), HERO["arcanist_m"]],
    ),
    "25-boss-rush": (
        "A dramatic bright backdrop split into three colour bands (green, teal, icy blue) with "
        "round rays. Three bosses loom side by side across the back, each huge: KING BLOBLIN the "
        "green slime king, OLD TOLLCRAB the bell-shell crab, and the TEMPEST ROC the storm eagle "
        "with wings spread. In front at the bottom middle, small and seen from behind, the RANGER "
        "hero faces them with his bow raised. Words: rainbow 'BEAT EVERY BOSS!' across the top; "
        "'YOU!' with its red arrow on the hero.",
        [BOSS["bloblin"][1], BOSS["tollcrab"][1], BOSS["roc"][1], HERO["ranger"]],
    ),
}


def find(short: str) -> str:
    hits = [n for n in JOBS if n == short or n.startswith(short + "-")]
    if len(hits) != 1:
        raise SystemExit(f"{short}: {len(hits)} thumbnails match")
    return hits[0]


def run(name: str) -> str:
    what, refs = JOBS[name]
    for ref in refs:
        if not ref.exists():
            return f"{name}: missing reference {ref}"
    (RAW / f"{name}.prompt.txt").write_text(HEAD + what + "\n", encoding="utf-8")
    args = ["codex", "exec", "--skip-git-repo-check", "-s", "read-only"]
    for ref in refs:
        args += ["-i", str(ref)]
    args.append("-")
    done = subprocess.run(
        args, input=HEAD + what, capture_output=True, text=True, encoding="utf-8", shell=True
    )
    log = done.stdout + done.stderr
    (RAW / f"{name}.log").write_text(log, encoding="utf-8")
    match = re.search(r"session id: ([0-9a-f-]+)", log)
    if not match:
        return f"{name}: no session id"
    images = sorted((GENERATED / match.group(1)).glob("*.png"))
    if not images:
        return f"{name}: no image"
    shutil.copy(images[-1], RAW / f"{name}.png")
    return f"{name}: ok"


def draw(names: list[str]) -> None:
    RAW.mkdir(exist_ok=True)
    names = [n for n in names if not (RAW / f"{n}.png").exists()]
    with ThreadPoolExecutor(WORKERS) as pool:
        for line in pool.map(run, names):
            print(line, flush=True)


def cut(names: list[str]) -> None:
    from PIL import Image

    for name in names:
        raw = RAW / f"{name}.png"
        if not raw.exists():
            continue
        im = Image.open(raw).convert("RGB")
        w, h = im.size
        # Codex draws 3:2 and fills it to the edges whatever it is told. To reach 16:9 without
        # cutting words or feet: flatten the picture by SQUASH (too little to see on blocky art),
        # then drop the calmest rows (plain sky or ground) from the top or the bottom.
        tall = round(1920 * h / w * SQUASH)
        im = im.resize((1920, tall), Image.LANCZOS)
        spare = tall - 1080
        top = 0
        if spare > 0:
            small = im.convert("L").resize((240, tall), Image.BILINEAR)
            px = small.load()
            busy = [sum(abs(px[x + 1, y] - px[x, y]) for x in range(239)) for y in range(tall)]
            run = [0]
            for b in busy:
                run.append(run[-1] + b)
            top = max(range(spare + 1), key=lambda t: run[t + 1080] - run[t])
        im = im.crop((0, top, 1920, top + 1080))
        im.save(HERE / f"t{name}.jpg", quality=88, subsampling=0)
        print(f"t{name}.jpg from {w}x{h}, {top} px off the top, {max(spare, 0) - top} off the bottom")


def sheet() -> None:
    from PIL import Image

    files = sorted(HERE.glob("t*.jpg"))
    cols, cw, ch = 5, 384, 216
    rows = (len(files) + cols - 1) // cols
    out = Image.new("RGB", (cols * cw, rows * ch), (20, 20, 28))
    for i, f in enumerate(files):
        out.paste(Image.open(f).resize((cw, ch), Image.LANCZOS), ((i % cols) * cw, (i // cols) * ch))
    out.save(HERE / "contact-sheet.jpg", quality=88)
    print(f"contact-sheet.jpg: {len(files)} thumbnails")


def main() -> None:
    which = sys.argv[1]
    names = [find(s) for s in sys.argv[2:]] or list(JOBS)
    if which == "draw":
        draw(names)
    elif which == "cut":
        cut(names)
    elif which == "sheet":
        sheet()


if __name__ == "__main__":
    main()
