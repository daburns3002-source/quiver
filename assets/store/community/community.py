"""Draws and cuts the two pictures of the game's Roblox community page (owner, 2026-12-08:
"create me a thumbnail and banner for the group", then "Bright drawn style", then "the square
icon should just be a design and the letters AB like a logo", then "Midnight blue").

    python -I assets/store/community/community.py draw banner icon   # or no names: both
    python -I assets/store/community/community.py cut

banner: the four heroes round the ARROWBORNE logo on the lobby plaza, in the look of the store's
        game-style thumbnails (their STYLE and EYE-CATCHING words). Codex draws 3:2; the banner is
        a 4:1 strip of it, 1920 x 480.
icon:   the letters AB in the logo's own lettering, the logo's arrow through them, on midnight
        blue. Codex drew the arrow wider than the middle square, so the square is taken 1400
        wide and the plain backdrop is carried on above and below. 512 x 512.

One Codex picture each (CLAUDE.md rule 9). Codex's sandbox cannot write here: its picture lands
in ~/.codex/generated_images/<session>/ and is copied to raw/ (on the PC, not in git, as the
thumbnails' raw/ folders). The hero sheets and the drawing call are the store thumbnails'
(`../egg-style/thumbs.py`); the style words are the game-style set's (`../game-style/thumbs.py`).
"""

import importlib.util
import re
import shutil
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

HERE = Path(__file__).resolve().parent
RAW = HERE / "raw"
STORE = HERE.parent
ASSETS = STORE.parent
GENERATED = Path.home() / ".codex" / "generated_images"

# The logo alone, as cut from the title picture: (left, top, right, bottom).
TITLE = ASSETS / "concepts" / "blocky" / "ui" / "intro" / "title.png"
LOGO_BOX = (425, 2, 1235, 255)
LOGO = RAW / "logo_ref.png"

# Where each picture is cut from Codex's 1536 x 1024.
BANNER_TOP = 296  # the 4:1 strip starts this many rows down
ICON_SIDE = 1400  # the square's side, wider than the picture is tall
ICON_CENTRE = 768  # the monogram's middle column, arrow ends included


def base():
    spec = importlib.util.spec_from_file_location("egg_thumbs", STORE / "egg-style" / "thumbs.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def style() -> tuple[str, str]:
    """The game-style set's own style words, from the head of its prompts."""
    spec = importlib.util.spec_from_file_location("game_thumbs", STORE / "game-style" / "thumbs.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    paras = module.HEAD.split("\n\n")
    return (
        next(p for p in paras if p.startswith("STYLE:")),
        next(p for p in paras if p.startswith("EYE-CATCHING:")),
    )


BANNER_USE = (
    "Use case: the wide banner of a blocky voxel action game's community page on Roblox. "
    "Generate ONE landscape image, 1536x1024. ONLY A WIDE STRIP ACROSS THE MIDDLE WILL BE "
    "USED: the picture is cropped to 4:1, keeping the middle 384 rows of the 1024 and losing "
    "everything above and below. So put EVERYTHING that matters inside that middle strip: the "
    "whole logo, and every hero's head, face, hands and weapon. Above the strip there is only "
    "more of the same sky, clouds and rooftops; below it only the heroes' bodies carrying on "
    "down and the same floor. It is ONE continuous picture from edge to edge: no separate "
    "band, bar, strip, border or frame anywhere, and no visible seam."
)
BANNER_LOGO = (
    "THE LOGO: the FIRST attached image is the game's logo, ARROWBORNE: two lines of chunky gold "
    "voxel letters (ARROW on the smaller top line, BORNE on the larger bottom line) on a dark "
    "stone plate, with a green leaf-fletched arrow running through behind the top line. Draw that "
    "same logo, copied EXACTLY (the letters, their gold colour, the dark stone outline, the arrow), "
    "level and not tilted, crisp, with a soft warm glow round it. Do not copy the sky and tree "
    "behind it in the reference. Spell it exactly: A-R-R-O-W, then B-O-R-N-E. The logo is the ONLY "
    "writing in the picture: no other words, no headline, no watermark, no game HUD, no numbers, "
    "no signs with words."
)
BANNER_REFS = (
    "REFERENCES: the SECOND attached image is a finished picture from the same set: match its "
    "look, its colours and its four heroes exactly, but do not copy its headline. The next four "
    "images are the four heroes' own model sheets (Ranger, Arcanist, Warden, Assassin): copy each "
    "one EXACTLY (shapes, colours, outfit, voxel build) and pose it; do not invent other "
    "characters and do not paste the sheets, their labels or their plain backgrounds into the "
    "picture. The LAST attached image is THE PLACE, the game's lobby plaza, shown from above: "
    "rebuild that same place (pale pink and cream checkered paving with red carpet lines, little "
    "voxel shops with red and gold roofs, voxel trees, the painted blue sky with big clouds) "
    "behind the heroes, seen from a low hero camera; never show it as a floating model or a map, "
    "and ignore any words or interface in it."
)
BANNER_THIS = (
    "THIS PICTURE: the lobby plaza under the painted sky. The ARROWBORNE logo sits in the "
    "exact centre of the picture, about a third of the picture's width, wholly inside the "
    "middle strip. Two heroes stand on each side of it, big and close, turned to the camera in "
    "bold poses, their heads level with the logo: at the far left the RANGER with his bow "
    "drawn, next to him the ARCANIST with her staff glowing; right of the logo the WARDEN with "
    "sword and shield, and at the far right the ASSASSIN with two daggers. A soft round glow "
    "behind each hero in its own colour: green, blue, red, purple. No hero covers any part of "
    "the logo, and no weapon crosses it. A few small plus-shaped sparkles round the logo."
)

ICON = (
    "Use case: the small square logo icon of a blocky voxel action game's community page on "
    "Roblox: a monogram, a clean logo design, NOT a scene. Generate ONE landscape image, "
    "1536x1024. ONLY THE SQUARE IN THE MIDDLE WILL BE USED: the picture is cropped to 1:1, keeping "
    "the middle 1024 columns and losing a strip 256 wide at the left and at the right. So the "
    "whole monogram sits inside that middle square, centred, clear of its edges and corners (the "
    "corners get rounded). In the two side strips there is only more of the same plain backdrop. "
    "It is shown very small (150 px, sometimes 48 px), so it is BIG, bold and simple.\n\n"
    "THE MONOGRAM: the attached image is the game's full logo, ARROWBORNE. Draw its short form: "
    "ONLY the two capital letters A and B, side by side, the same height, in EXACTLY the logo's "
    "own lettering: chunky blocky letters built from small gold bricks with visible voxel steps, "
    "bright gold at the top shading to orange at the bottom, each letter with the same thick dark "
    "brown stone outline, the two outlines joined into one dark stone plate that hugs the pair. "
    "The logo's arrow runs level through the pair behind the letters, exactly as in the reference: "
    "its green leaf fletching sticks out at the left of the plate and its green pointed arrowhead "
    "at the right. The monogram is crisp, level (not tilted), centred, and about three quarters "
    "of the middle square's width, the arrow's two ends included. Spell it exactly: the letter A, "
    "then the letter B. Nothing else is written anywhere: no other letters, no words, no "
    "watermark.\n\n"
    "NO characters, NO buildings, NO scenery, NO frame, NO border, NO badge ring, NO banner "
    "ribbon. Flat, clean graphic logo art with the game's voxel bricks.\n\n"
    "THE BACKDROP: plain deep midnight navy, a touch lighter and more cyan toward the middle, "
    "with ONE big soft round cyan glow behind the monogram and a warm gold glow hugging the "
    "letters. A few small plus-shaped white sparkles (thin + crosses) of different sizes "
    "scattered round it. Nothing else."
)


def jobs() -> dict[str, tuple[str, list[Path]]]:
    hero = base().HERO
    look, eye = style()
    return {
        "banner": (
            "\n\n".join([BANNER_USE, look, eye, BANNER_LOGO, BANNER_REFS, BANNER_THIS]),
            [
                LOGO,
                STORE / "game-style" / "t09-pick-your-class.jpg",
                hero["ranger"],
                hero["arcanist"],
                hero["warden"],
                hero["assassin"],
                STORE / "thumb-1-lobby.png",
            ],
        ),
        "icon": (ICON, [LOGO]),
    }


def run(job: tuple[str, tuple[str, list[Path]]]) -> str:
    name, (text, refs) = job
    for ref in refs:
        if not ref.exists():
            return f"{name}: missing reference {ref}"
    (RAW / f"{name}.prompt.txt").write_text(text + "\n", encoding="utf-8")
    args = ["codex", "exec", "--skip-git-repo-check", "-s", "read-only"]
    for ref in refs:
        args += ["-i", str(ref)]
    args.append("-")
    done = subprocess.run(args, input=text, capture_output=True, text=True, encoding="utf-8", shell=True)
    log = done.stdout + done.stderr
    match = re.search(r"session id: ([0-9a-f-]+)", log)
    if not match:
        return f"{name}: no session id"
    images = sorted((GENERATED / match.group(1)).glob("*.png"))
    if not images:
        return f"{name}: no image"
    shutil.copy(images[-1], RAW / f"{name}.png")
    return f"{name}: ok"


def draw(names: list[str]) -> None:
    from PIL import Image

    RAW.mkdir(exist_ok=True)
    Image.open(TITLE).convert("RGB").crop(LOGO_BOX).save(LOGO)
    all_jobs = jobs()
    picked = [(n, all_jobs[n]) for n in (names or list(all_jobs))]
    with ThreadPoolExecutor(2) as pool:
        for line in pool.map(run, picked):
            print(line, flush=True)


def cut() -> None:
    from PIL import Image, ImageFilter

    b = Image.open(RAW / "banner.png").convert("RGB")
    w, h = b.size
    strip = round(w / 4)
    b.crop((0, BANNER_TOP, w, BANNER_TOP + strip)).resize((1920, 480), Image.LANCZOS).save(
        HERE / "community-banner.png"
    )

    i = Image.open(RAW / "icon.png").convert("RGB")
    w, h = i.size
    left = ICON_CENTRE - ICON_SIDE // 2
    mid = i.crop((left, 0, left + ICON_SIDE, h))
    pad = (ICON_SIDE - h) // 2
    # Above and below: the picture's own edge rows (plain backdrop), stretched and softened.
    top = mid.crop((0, 0, ICON_SIDE, 6)).resize((ICON_SIDE, pad), Image.BILINEAR)
    bottom = mid.crop((0, h - 6, ICON_SIDE, h)).resize((ICON_SIDE, pad), Image.BILINEAR)
    square = Image.new("RGB", (ICON_SIDE, ICON_SIDE))
    square.paste(top.filter(ImageFilter.GaussianBlur(24)), (0, 0))
    square.paste(mid, (0, pad))
    square.paste(bottom.filter(ImageFilter.GaussianBlur(24)), (0, pad + h))
    square.resize((512, 512), Image.LANCZOS).save(HERE / "community-icon.png")
    print("cut community-banner.png (1920 x 480) and community-icon.png (512 x 512)")


def main() -> None:
    if len(sys.argv) < 2 or sys.argv[1] not in ("draw", "cut"):
        raise SystemExit(__doc__)
    if sys.argv[1] == "draw":
        draw(sys.argv[2:])
    else:
        cut()


if __name__ == "__main__":
    main()
