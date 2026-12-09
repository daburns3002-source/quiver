"""Draws the area cutscenes' frames with ChatGPT Codex (owner's rule), the way
the opening's King Bloblin frames were drawn (frames.py): a storyboard first,
then each beat's key frame from its storyboard panel, then the beat's other
frames as edits of the one before, so the characters and the place stay the
same. Owner, 2026-12-03: one cutscene per area 2-6, each its own kind of scene
(not the opening's messenger), approved from area-cutscenes-plan v2.

Each frame lands in areas_raw/<frame>.png (1536 x 1024; the cutscene shows its
middle 16:9 band, cut by assets/ui/story/cut_areas.py). Storyboard pages land
in areas_raw/<area>_board<page>.png.

    python -I assets/concepts/blocky/ui/story/areas.py boards thornwood
    python -I assets/concepts/blocky/ui/story/areas.py keys thornwood
    python -I assets/concepts/blocky/ui/story/areas.py tweens thornwood
    python -I assets/concepts/blocky/ui/story/areas.py keys thornwood t04 t09a   # just these
    python -I assets/concepts/blocky/ui/story/areas.py sheet thornwood            # numbered contact sheet
"""

import re
import shutil
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

HERE = Path(__file__).resolve().parent
ASSETS = HERE.parents[3]
RAW = HERE / "areas_raw"
GENERATED = Path.home() / ".codex" / "generated_images"
WORKERS = 4
PER_PAGE = 9

CONCEPTS = ASSETS / "concepts" / "blocky"
ENEMIES = CONCEPTS / "enemies"
ARENAS = CONCEPTS / "arenas"
ICONS = ASSETS / "ui" / "boss_banner" / "icons"
FRAMES = ASSETS / "ui" / "story" / "frames"
BEATS = ASSETS / "ui" / "story" / "beats"

BOARD_STYLE = HERE / "storyboard_b1.png"  # the opening's approved storyboard page
OPENING = FRAMES / "f02d.jpg"  # a finished frame of the opening: the style
HEROES = FRAMES / "f22b.jpg"  # the three heroes, front
BEHIND = FRAMES / "f23a.jpg"  # the three heroes from behind

HERO_TEXT = """The three HEROES, exactly as in the opening cutscene (attached frame): the ARCANIST, a girl with long brown hair, a deep-blue robe with gold trim and a blue hood, a wooden staff topped with a green crystal; the RANGER, a boy in a green hood and tunic with a quiver of arrows and the TWIG BOW (ONE bow: a single continuous curved wooden limb of chunky brown segments, a green-wrapped grip with a gold ring above and below it, a little leaf cluster at each tip, ONE thin straight string); the WARDEN, a boy with BROWN hair (never blond or orange) under a snug, all-red knit cap with a rolled brim (red to the top: never a brown top, never a beret, never a pointed hood), a long red cape, brown leather armour and a big wooden greatsword. They are small, chibi and cute."""

PIXEL = """2D blocky pixel art exactly like the opening cutscene's attached frame: chunky pixels, flat 2-3 tone shading, thick near-black ink outlines, bright saturated colours, cube-shaped leaves, blocks and stones. No smooth gradients, no blur, no 3D rendering, no photo look. Cute and a little spooky at most: nothing gory."""

FRAMING = """Output ONE image, 1536 x 1024, a single full-screen frame of a 2D cutscene (not a storyboard page): no panel border, no number, no text, no letters, no words anywhere. It will be cropped to 16:9, so keep everything important inside the middle band; the top 80 px and bottom 80 px must be only extendable background."""


# Each area: its references (after the style frame), what they are, the place
# and the boss in words, and its beats in order. A beat is its panel's
# picture (the key frame) and the changes that make each further frame.
AREAS: dict = {
    "thornwood": {
        "prefix": "t",
        "refs": [
            CONCEPTS / "boss02_thornweaver.jpg",
            ICONS / "boss02_broodmother.png",
            ARENAS / "area02_thornwood.jpg",
            ENEMIES / "act1" / "bramble_boar.jpg",
        ],
        "who": "the Broodmother's design sheet, her 2D face icon, the Thornwood arena sheet, the Bramble Boar's sheet",
        "place": "THE THORNWOOD, exactly as on its arena sheet: a dark tangled wood of twisted thorn trees and brambles, gloomy green-grey light, roots and thorny vines, old cobwebs strung in the branches.",
        "cast": "THE BROODMOTHER, exactly as on her design sheet and icon: a huge spider queen with thorny bramble legs and a glowing abdomen; her body has NO webs on it. THORNLINGS are tiny thorn spiders (her babies). A BOARLET is a baby Bramble Boar (its sheet attached, small and round).",
        "beats": [
            ("the three heroes, small, seen from behind at the edge of the dark Thornwood; the green slime trail from the sunny Mossy Glade behind them runs in between the thorn trees; cobwebs in the branches.", []),
            ("the heroes creep in single file down the slime trail between thorn trunks, seen from the side walking to the right: the Ranger in front with an arrow on the string, the Arcanist's crystal glowing faintly, the Warden at the back.",
             ["the next step: all three a step further to the right, each one's feet in the next stride, everything else the same."]),
            ("beside the path, a little BOARLET is wrapped up in a white silk cocoon hanging from a thorn branch, only its snout and two little eyes sticking out, wriggling; comic.", []),
            ("a thick white web strand stretched across the path at chest height; the Warden reaches out and pokes it with the tip of his wooden greatsword, the other two watching.", []),
            ("extreme close-up of the web strand bent by the greatsword's tip pushing it.",
             ["the greatsword's tip has let go and the strand is shivering: drawn as a few faint wavy after-images with little curved motion marks, a tiny dew drop flying off."]),
            ("a WIDE panorama for a camera pan from left to right: one web strand runs from the far left edge across the whole frame deeper into the wood, a shiver (a wavy bend) travelling along it; the trees get darker and more tangled toward the right edge, where the strand joins a giant web in deep shadow. No heroes in it.", []),
            ("deep in the darkest part of the Thornwood: a GIANT web strung between thorn trees, and at its middle a huge dark shape, only its outline visible in the gloom (the Broodmother, unlit), a faint glow from her abdomen.", []),
            ("close-up: one of the Broodmother's thorny bramble legs resting on the web strand, feeling it shiver, dark wood behind.", []),
            ("close-up of the Broodmother's head in the dark, all but two of her eyes shut: just two eyes open and glowing.",
             ["now five of her eyes are open and glowing.", "now all eight of her eyes are open and glowing."]),
            ("close-up: the Broodmother's face in the dark, eight glowing eyes, a slow wide fangy grin (cute-creepy, not gory).", []),
            ("back with the three heroes on the path, seen from the front, all quiet; the Arcanist looks up into the branches; the web strand beside them is still.", []),
            ("close on the heroes: a single silk thread drops down from above and dangles right behind the Ranger's shoulder; he hasn't noticed.", []),
            ("the three heroes, seen from the front, slowly turning their heads to look behind them, eyes wide.",
             ["they have turned all the way round: now seen from behind, facing away from us into the dark."]),
            ("THE BROODMOTHER hangs upside down on a silk thread right in front of the heroes, huge, filling the frame above them, all eight eyes glowing, her abdomen glowing; the three tiny heroes seen from behind at the bottom.", []),
            ("wide: the Broodmother shrieks, mouth open, fangs out; dozens of THORNLINGS pour down silk threads all round the clearing.", []),
            ("the three heroes back to back in the middle of the path, weapons up (the Ranger's bow drawn, the Arcanist's staff glowing, the Warden's greatsword raised), Thornlings closing in around them.",
             ["the camera a little closer: the heroes' faces determined, the Thornlings a step nearer."]),
            ("wide from above: the Broodmother shooting back up into the canopy on her thread, white web lines zipping shut between the trees all round the clearing, sealing the heroes in; their tiny figures in the middle.", []),
        ],
    },
    "village": {
        "prefix": "d",
        "refs": [
            CONCEPTS / "boss05_old_tollcrab.jpg",
            ICONS / "boss03_old_tollcrab.png",
            ARENAS / "area03_drowned_village_v2.png",
            ENEMIES / "act2" / "drowned_zombie.jpg",
        ],
        "who": "Old Tollcrab's design sheet, his 2D face icon, the Drowned Village arena sheet, the Drowned Zombie's sheet",
        "place": "THE DROWNED VILLAGE, exactly as on its arena sheet: a little fishing village of blocky wooden houses, a stone church with a tall bell tower, jetties and lanterns; in the flashback it is dry and whole by a calm lake, in the present it is flooded with still green water, rooftops and the leaning church tower sticking out, mist.",
        "cast": "OLD TOLLCRAB, exactly as on his design sheet and icon: a giant hermit crab living in a barnacled bronze church bell as his shell. DROWNED ZOMBIES as on their sheet.",
        "beats": [
            ("long ago, a sunny late afternoon: a cheerful little fishing village of blocky wooden houses on the shore of a calm lake, lanterns on posts, little fishing boats at a wooden jetty, and a stone church with a tall bell tower holding a big bronze bell (the same village as the arena sheet, but dry and whole, before any flood).", []),
            ("close on the end of the wooden jetty at sunset: a TINY red hermit crab, no shell, sits on a post looking up at the church tower, where the big bronze bell swings; golden light.",
             ["the bell has swung the other way with little ringing marks round it; the tiny crab's stalk eyes are raised, happy."]),
            ("night, the same village: bubbles rising in the lake, and murky green-brown bog water creeping up the cobbled street between the houses, lanterns lit.",
             ["the water higher, over the bottom step of the houses."]),
            ("night: the water over the doorsteps, boats drifting away from the jetty, half the lanterns out.",
             ["the water up to the windows, all lanterns out but one, a boat floating past a roof."]),
            ("the church at night, waist-deep in water, its tower starting to lean, the bronze bell swinging in it.",
             ["the tower leaning far over and the bell falling out of it toward the water, a big splash beginning."]),
            ("underwater: the big bronze bell lying on its side in the mud in a cloud of silt, moonlight rays through the murky water; the tiny crab scuttling into its open mouth.", []),
            ("underwater, the bell on its side in the mud: a few barnacles and weeds on it, the small crab peeking out of its mouth.",
             ["many more barnacles and weeds on the bell; the crab inside is much bigger now, its claws filling the bell's mouth.",
              "the bell crusted all over with barnacles and weed like Old Tollcrab's sheet, a GIANT crab inside, only two huge claws and stalk eyes showing in its mouth, eyes shut, asleep."]),
            ("NOW, a moonlit night: the flooded village as on the arena sheet, rooftops and the leaning church tower sticking out of still green water, mist, broken jetties; in the foreground the three heroes, seen from behind, arrive where a road runs down into the water.", []),
            ("the three heroes, front view, at the water's edge, looking out across the still misty water; moonlight; quiet.", []),
            ("wide over the flooded square: a big ring of ripples spreading across the still water from deep below its middle, a pale glow under the water.", []),
            ("low close-up of the heroes' boots at the water's edge: the ripples reach them and they step back.", []),
            ("wide: DROWNED ZOMBIES rising out of the water all over the flooded village, heads and shoulders breaking the surface.",
             ["the zombies risen to the waist, arms out, more of them."]),
            ("the middle of the flooded square: the water bulging up into a big dome, bubbles bursting.", []),
            ("OLD TOLLCRAB bursts up out of the water wearing his barnacled bronze bell, water pouring off it, claws high.",
             ["fully up, towering over the square, claws open, stalk eyes glowing, water still streaming off."]),
            ("Old Tollcrab bangs one huge claw on his bell: BONG: big pale shockwave rings blast out across the water, and the village's old lanterns flare green all at once.", []),
            ("the three heroes, front view, at the water's edge, weapons ready, green lantern light on them, determined.", []),
        ],
    },
    "caverns": {
        "prefix": "c",
        "refs": [
            CONCEPTS / "boss06_grandmother_gulp.jpg",
            ICONS / "boss04_grandmother_gulp.png",
            ARENAS / "area04_bogheart_caverns_v2.png",
            ENEMIES / "act2" / "glowcap.jpg",
            ENEMIES / "act2" / "spore_puff.jpg",
            BEATS / "b3c.jpg",
        ],
        "who": "Grandmother Gulp's design sheet, her 2D face icon, the Bogheart Caverns arena sheet, the Glowcap's sheet, the Spore Puff's sheet, a story frame of the drained church with the glowing way down",
        "place": "BOGHEART CAVERNS, exactly as on its arena sheet: a vast dark cavern of giant glowing mushrooms, roots and dripping rock, a glowing bog lake, soft green and gold glow in the dark.",
        "cast": "GRANDMOTHER GULP, exactly as on her design sheet and icon: an enormous warty toad with glowing fungus on her back. GLOWCAPS and SPORE PUFFS as on their sheets.",
        "beats": [
            ("inside the drained old church (as in the attached story frame): a glowing green crack split open in the stone floor; the three heroes kneel at its edge peering down, faces lit green.", []),
            ("inside the crack: the three heroes climb down a thick twisted root into the dark, one above the other, the glow far below.",
             ["further down: the crack's light only a thin line far above them."]),
            ("pitch black cave, almost all dark: only the Arcanist's green crystal glowing, lighting the three heroes' faces close together.", []),
            ("a cave path ahead in the dark: the first GLOWCAP beside the path lights up, glowing.",
             ["a whole row of Glowcaps lit up along the path, leading on into the cavern, the heroes following."]),
            ("close on the three heroes' boots on the dry cave path; a big pale ring of air (a deep GULP sound) passing through the cave.",
             ["dark bog water has risen round their ankles, ripples spreading."]),
            ("the cave tunnel: ripples running across the water, SPORE PUFFS on the walls puffing out little clouds, the heroes looking round.", []),
            ("a HUGE glowing bog lake in a vast cavern of giant glowing mushrooms; in its middle a big round mossy island covered in warts and glowing fungus, a soft golden glow deep inside it; the heroes small on the shore.", []),
            ("the heroes hopping across big lily pads toward the mossy island, mid-jump.",
             ["the next jump, nearer the island, the Warden landing with a splash."]),
            ("on top of the mossy island: the three heroes standing on soft warty moss and glowing fungus, looking round; the moss swells up under their feet as if breathing.", []),
            ("close: the Ranger looking down at his feet: a golden glow pulsing under the warty moss (a great pearl inside).", []),
            ("the whole island tilting, the heroes losing their balance, water sloshing off its sides.", []),
            ("from the water level: at the front of the mossy island two ENORMOUS eyes open: the island is a giant toad's head and back.", []),
            ("GRANDMOTHER GULP rising up out of the bog lake, the three tiny heroes clinging on to her warty back among the glowing fungus.",
             ["fully up, huge, water pouring off her, the heroes sliding."]),
            ("the three heroes sliding down her warty side.",
             ["the heroes splashing down into the shallows by the shore."]),
            ("Grandmother Gulp opens her huge mouth wide and GULPS: the bog lake swells up into a big wave round her.", []),
            ("the three heroes on the shore bracing, weapons up, the wave of bog coming, glowing mushrooms around.", []),
        ],
    },
    "cliffs": {
        "prefix": "w",
        "refs": [
            CONCEPTS / "boss07_tempest_roc.jpg",
            ICONS / "boss05_tempest_roc.png",
            ARENAS / "area05_windswept_cliffs.jpg",
        ],
        "who": "the Tempest Roc's design sheet, its 2D face icon, the Windswept Cliffs arena sheet",
        "place": "THE WINDSWEPT CLIFFS, exactly as on its arena sheet: towering crags and cliff ledges high above the clouds, rope bridges of wooden planks, a dark stormy sky.",
        "cast": "THE TEMPEST ROC, exactly as on its design sheet and icon: a giant storm bird with lightning on its wingtips.",
        "beats": [
            ("storm clouds over towering cliffs and crags; a long rope bridge of wooden planks hangs between two peaks over a drop into the clouds.", []),
            ("the three heroes step out onto the rope bridge, the bridge swaying, seen from the side.",
             ["a few steps further, the bridge swung the other way."]),
            ("close: the wind howls: the Arcanist's blue hood blows back off her head, her hair streaming.",
             ["now close on the Warden gripping the rope rail with both hands, his red cape blown straight out."]),
            ("halfway across: a plank snaps under the Warden's foot and spins down into the clouds far below, the other two grabbing his arms.", []),
            ("the three heroes on the bridge under a dark storm sky.",
             ["a lightning flash: the whole sky lit white, and in the clouds behind the heroes a GIANT winged bird silhouette, black against the flash."]),
            ("dark again: the silhouette is gone; the heroes look round in every direction.", []),
            ("the wind stops dead: the bridge hangs perfectly still, the capes hang limp, the clouds below go quiet.", []),
            ("looking down past the bridge: the clouds below it parting, a dark shape rising.", []),
            ("THE TEMPEST ROC rises up right beside the bridge, its head as big as the three heroes, eye level with them.",
             ["fully risen, wings spread wide behind the bridge, lightning crackling at the wingtips."]),
            ("extreme close-up of the Roc's huge eye, the three tiny heroes on the bridge reflected in it.", []),
            ("the Roc SCREECHES, beak wide open, a blast of wind and sparks hitting the bridge, the heroes' capes and hoods flying back, the bridge bucking.", []),
            ("one beat of its giant wings throws the three heroes along the bridge toward the far cliff, flying through the air.",
             ["the three heroes tumbling onto the rocky cliff ledge at the end of the bridge."]),
            ("wide: the Tempest Roc soaring up into the storm clouds, lightning crackling all round it.", []),
            ("the three heroes picking themselves up on the cliff ledge, looking up into the storm, determined.", []),
        ],
    },
    "frostpeak": {
        "prefix": "p",
        "refs": [
            CONCEPTS / "boss08_rimeheart.jpg",
            ICONS / "boss06_rimeheart.png",
            ARENAS / "area06_frostpeak_pass.jpg",
        ],
        "who": "Rimeheart's design sheet, his 2D face icon, the Frostpeak Pass arena sheet",
        "place": "FROSTPEAK PASS, exactly as on its arena sheet: a snowy mountain pass of blocky snow and ice, frosted pines, icy rocks, falling snow.",
        "cast": "RIMEHEART, THE YETI KING, exactly as on his design sheet and icon: a massive yeti with an ice crown and a glowing frozen heart.",
        "beats": [
            ("a blizzard on the snowy mountain pass: the three heroes trudge up the snowy path, small, shivering, snow piled on their shoulders.", []),
            ("close-up of the Ranger's face under his green hood, nose red, nose twitching, eyes watering.",
             ["head tipped back, eyes squeezed shut, mouth open, about to sneeze; the other two looking at him."]),
            ("ACHOO! The Ranger sneezes hugely, head thrown forward, a big puff of frosty breath; the other two jump.", []),
            ("wide: the sneeze's echo (pale rings) rolling up the snowy mountainside toward the peak.", []),
            ("the peak: a huge rounded snow mound on a ledge; a crack runs across it.", []),
            ("close: two big angry eyes open in the snow mound: someone was asleep under the snow.", []),
            ("RIMEHEART shaking off the snow as he gets up from under it, snow flying.",
             ["standing at full height on the peak, huge, snow flying off him, his frozen heart glowing."]),
            ("Rimeheart beats his chest with both fists, his frozen heart glowing.",
             ["Rimeheart ROARS, mouth wide open, frosty breath blasting out, snow shaking off the peaks."]),
            ("the mountainside cracks below Rimeheart and a slab of snow starts to slide.",
             ["a huge avalanche roaring down the mountain."]),
            ("the three heroes, front view, looking up at the coming avalanche; the Arcanist and the Warden glare at the Ranger, who grins sheepishly (comic).", []),
            ("the three heroes running away down the path toward us, the avalanche behind them.",
             ["the avalanche closer, snow spray over them."]),
            ("the heroes diving into a small ice cave in the rock wall.",
             ["the avalanche thundering past the cave mouth, snow pouring over it."]),
            ("the cave mouth buried in snow; on top of the snow pile above it, Rimeheart stands and roars down at it.", []),
        ],
    },
}


def frames_of(area: str) -> list[tuple[str, int, int]]:
    """(frame name, beat number from 1, frame index in the beat from 0)."""
    spec = AREAS[area]
    out = []
    for n, (_, changes) in enumerate(spec["beats"], start=1):
        count = 1 + len(changes)
        for i in range(count):
            suffix = "abcdefgh"[i] if count > 1 else ""
            out.append((f"{spec['prefix']}{n:02d}{suffix}", n, i))
    return out


def style(area: str) -> str:
    spec = AREAS[area]
    return f"""Style: {PIXEL}

The place: {spec['place']}

{spec['cast']}

{HERO_TEXT}"""


def board_jobs(area: str) -> dict:
    spec = AREAS[area]
    beats = spec["beats"]
    jobs = {}
    for page in range(0, (len(beats) + PER_PAGE - 1) // PER_PAGE):
        first = page * PER_PAGE
        panels = beats[first : first + PER_PAGE]
        lines = "\n".join(f"{first + i + 1}. {text}" for i, (text, _) in enumerate(panels))
        jobs[f"{area}_board{page + 1}"] = {
            "refs": [BOARD_STYLE, *spec["refs"], HEROES],
            "prompt": f"""Use your image generation tool to make ONE image, 1536 x 1024 (landscape): one page of a STORYBOARD for a short 2D story cutscene in a cute blocky archery adventure game on Roblox. {len(panels)} panels in a 3-wide grid, every panel a 16:9 landscape rectangle with a thick dark border, a small white number in a dark square in each panel's top-left corner (the numbers given below), on a dark charcoal background. No other text anywhere, no captions, no speech bubbles.

Attached, in order: an approved storyboard page of the game's opening cutscene (match its look exactly), {spec['who']}, a frame of the opening with the three heroes.

Keep every character and the place EXACTLY as on their sheets and consistent from panel to panel.

{style(area)}

Panels on this page:
{lines}""",
        }
    return jobs


def key_jobs(area: str) -> dict:
    spec = AREAS[area]
    jobs = {}
    for name, n, i in frames_of(area):
        if i != 0:
            continue
        page = (n - 1) // PER_PAGE + 1
        text = spec["beats"][n - 1][0]
        jobs[name] = {
            "refs": [RAW / f"{area}_board{page}.png", OPENING, *spec["refs"], HEROES],
            "prompt": f"""Use your image generation tool to draw panel {n} of the FIRST attached image (an approved storyboard page; the panels are numbered in their top-left corners) as one finished, detailed, full-size cutscene frame: the same composition, camera, characters and place as that panel, drawn larger and cleaner.

Attached after it, in order: a finished frame of the game's opening cutscene (match its look exactly), {spec['who']}, a frame of the opening with the three heroes.

The frame: {text}

{FRAMING}

{style(area)}""",
        }
    return jobs


def tween_jobs(area: str) -> dict:
    spec = AREAS[area]
    jobs = {}
    previous = ""
    for name, n, i in frames_of(area):
        if i > 0:
            change = spec["beats"][n - 1][1][i - 1]
            jobs[name] = {
                "base": previous,
                "refs": [spec["refs"][1], HEROES],
                "prompt": f"""Use your image generation tool to EDIT the FIRST attached image (a frame of a 2D pixel-art cutscene, 1536 x 1024). Output ONE image of exactly the same size: the NEXT frame of the animation, identical to the input (camera, background, lighting, colours, style, every character's look) except for this change:

{change}

Nothing else changes. No text, no letters, no border.

{style(area)}""",
            }
        previous = name
    return jobs


def run(name: str, job: dict) -> str:
    out = RAW / f"{name}.png"
    refs = list(job["refs"])
    if "base" in job:
        refs.insert(0, RAW / f"{job['base']}.png")
    missing = [str(r) for r in refs if not Path(r).exists()]
    if missing:
        return f"{name}: missing {missing}"
    args = ["codex", "exec", "--skip-git-repo-check", "-s", "read-only"]
    for ref in refs:
        args += ["-i", str(ref)]
    args.append("-")
    done = subprocess.run(
        args, input=job["prompt"], capture_output=True, text=True, encoding="utf-8", shell=True
    )
    log = done.stdout + done.stderr
    (RAW / f"{name}.log").write_text(log, encoding="utf-8")
    match = re.search(r"session id: ([0-9a-f-]+)", log)
    if not match:
        return f"{name}: no session id"
    images = sorted((GENERATED / match.group(1)).glob("*.png"))
    if not images:
        return f"{name}: no image"
    shutil.copy(images[-1], out)
    return f"{name}: ok"


def sheet(area: str) -> None:
    """A numbered contact sheet of the area's frames (their 16:9 bands), for the owner."""
    from PIL import Image, ImageDraw, ImageFont

    names = [n for n, _, _ in frames_of(area)]
    cols = 4
    tw, th = 480, 270
    rows = (len(names) + cols - 1) // cols
    page = Image.new("RGB", (cols * (tw + 8) + 8, rows * (th + 8) + 8), (30, 30, 34))
    draw = ImageDraw.Draw(page)
    try:
        font = ImageFont.truetype("arialbd.ttf", 28)
    except OSError:
        font = ImageFont.load_default()
    for k, name in enumerate(names):
        x = 8 + (k % cols) * (tw + 8)
        y = 8 + (k // cols) * (th + 8)
        path = RAW / f"{name}.png"
        if path.exists():
            image = Image.open(path).convert("RGB")
            if image.size != (1536, 1024):
                image = image.resize((1536, round(image.height * 1536 / image.width)))
            top = (image.height - 864) // 2
            page.paste(image.crop((0, top, 1536, top + 864)).resize((tw, th)), (x, y))
        label = f"{k + 1}"
        draw.rectangle((x, y, x + 16 + 18 * len(label), y + 38), fill=(0, 0, 0))
        draw.text((x + 8, y + 4), label, fill=(255, 255, 255), font=font)
    out = RAW / f"{area}_sheet.jpg"
    page.save(out, quality=85)
    print(out)


def bands(area: str) -> None:
    """The area's frames as 1280 x 720 16:9 bands, numbered in play order, for its Claude Design clip."""
    from PIL import Image

    out = RAW / "design" / area
    out.mkdir(parents=True, exist_ok=True)
    for k, (name, _, _) in enumerate(frames_of(area)):
        path = RAW / f"{name}.png"
        if not path.exists():
            print(f"{name}: not drawn yet")
            continue
        image = Image.open(path).convert("RGB")
        if image.size != (1536, 1024):
            image = image.resize((1536, round(image.height * 1536 / image.width)))
        top = (image.height - 864) // 2
        band = image.crop((0, top, 1536, top + 864)).resize((1280, 720), Image.LANCZOS)
        band.save(out / f"{k + 1:02d}_{name}.jpg", quality=90)
    print(out)


def main() -> None:
    which, area = sys.argv[1], sys.argv[2]
    if which == "sheet":
        sheet(area)
        return
    if which == "bands":
        bands(area)
        return
    jobs = {"boards": board_jobs, "keys": key_jobs, "tweens": tween_jobs}[which](area)
    names = sys.argv[3:] or list(jobs)
    RAW.mkdir(exist_ok=True)
    if which == "tweens":
        # each edits the frame before it, so a beat's frames go in order
        chains: dict[str, list[str]] = {}
        for name in names:
            chains.setdefault(name[:3], []).append(name)

        def chain(group: list[str]) -> str:
            return "\n".join(run(n, jobs[n]) for n in group)

        with ThreadPoolExecutor(WORKERS) as pool:
            for line in pool.map(chain, chains.values()):
                print(line, flush=True)
        return
    with ThreadPoolExecutor(WORKERS) as pool:
        for line in pool.map(lambda n: run(n, jobs[n]), names):
            print(line, flush=True)


if __name__ == "__main__":
    main()
