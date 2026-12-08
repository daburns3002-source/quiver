"""Builds two of the game-style thumbnails from the game's own art, nothing drawn anew.

The owner on the drawn ones (2026-12-08): "the bow on the upgrade thumbnail is
backwards, also the skins thumbnail looks weird. include mythic skins and make it
look not so ai". Codex had redrawn the Multishot icon with its bow the wrong way
round and invented the Neon Circuit weapons' shapes. So these two are laid out here
from the real pieces: the level-up cards (`assets/ui/glow_toy_cards/`: card body,
banner, icon on its tile), the Mythic weapons' shop pictures (`assets/ui/shop/icons/`),
the store captures behind them, and Fredoka One, the game's font.

    python -I assets/store/game-style/compose.py <FredokaOne.ttf>

writes t11-level-up-cards.jpg and t20-mythic-skins.jpg (1920 x 1080). The font file
is not in the repo: pass the path to a Fredoka One .ttf (Google Fonts, OFL).
"""

import math
import random
import sys
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

HERE = Path(__file__).resolve().parent
STORE = HERE.parent
UI = STORE.parent / "ui"
CARDS = UI / "glow_toy_cards"
WEAPONS = UI / "shop" / "icons"
W, H = 1920, 1080

NAVY = (16, 24, 58)
GOLD = ((255, 222, 64), (255, 140, 28))
PINK = ((255, 120, 200), (255, 40, 150))
WHITE = ((255, 255, 255), (228, 236, 255))

FONT = ""


def font(size: int) -> ImageFont.FreeTypeFont:
    return ImageFont.truetype(FONT, size)


def gradient(size: tuple[int, int], top: tuple, bottom: tuple) -> Image.Image:
    w, h = size
    column = Image.new("RGB", (1, h))
    for y in range(h):
        t = y / max(h - 1, 1)
        column.putpixel((0, y), tuple(round(a + (b - a) * t) for a, b in zip(top, bottom)))
    return column.resize((w, h))


def headline(parts: list[tuple[str, tuple]], size: int, tilt: float = -3.0) -> Image.Image:
    """The thumbnails' lettering: gradient fill, navy outline, white outer stroke, shadow."""
    f = font(size)
    edge, rim = round(size * 0.11), round(size * 0.05)
    pad = edge + rim + 30
    text = "".join(word for word, _ in parts)
    box = ImageDraw.Draw(Image.new("L", (1, 1))).textbbox((0, 0), text, font=f, stroke_width=edge + rim)
    w, h = box[2] - box[0] + 2 * pad, box[3] - box[1] + 2 * pad
    at = (pad - box[0], pad - box[1])
    out = Image.new("RGBA", (w, h))

    def mask(stroke: int) -> Image.Image:
        m = Image.new("L", (w, h))
        ImageDraw.Draw(m).text(at, text, font=f, fill=255, stroke_width=stroke, stroke_fill=255)
        return m

    shadow = Image.new("RGBA", (w, h), (4, 8, 30, 0))
    shadow.putalpha(mask(edge + rim).filter(ImageFilter.GaussianBlur(6)).point(lambda v: round(v * 0.6)))
    out.alpha_composite(ImageChops.offset(shadow, 0, 14))
    out.paste((255, 255, 255, 255), (0, 0), mask(edge + rim))
    out.paste(NAVY + (255,), (0, 0), mask(edge))
    x = at[0]
    for word, (top, bottom) in parts:
        m = Image.new("L", (w, h))
        ImageDraw.Draw(m).text((x, at[1]), word, font=f, fill=255)
        ink = m.getbbox()
        fill = Image.new("RGB", (w, h), bottom)
        if ink:
            fill.paste(gradient((w, ink[3] - ink[1]), top, bottom), (0, ink[1]))
        out.paste(fill, (0, 0), m)
        x += f.getlength(word)
    return out.rotate(tilt, Image.BICUBIC, expand=True)


def label(text: str, size: int, width: int = 0) -> Image.Image:
    """White words with a navy outline, as on the game's cards; wrapped to `width` if given."""
    f = font(size)
    stroke = max(3, round(size * 0.14))
    lines = [text]
    if width:
        lines, line = [], ""
        for word in text.split():
            trial = (line + " " + word).strip()
            if line and f.getlength(trial) > width:
                lines.append(line)
                line = word
            else:
                line = trial
        lines.append(line)
    step = round(size * 1.12)
    w = round(max(f.getlength(l) for l in lines)) + 4 * stroke
    out = Image.new("RGBA", (w, step * len(lines) + 4 * stroke))
    d = ImageDraw.Draw(out)
    for i, l in enumerate(lines):
        d.text((w / 2, 2 * stroke + i * step), l, font=f, fill="white", anchor="ma",
               stroke_width=stroke, stroke_fill=NAVY)
    return out


def fit(text: str, size: int, width: int) -> Image.Image:
    while font(size).getlength(text) > width and size > 12:
        size -= 2
    return label(text, size)


def backdrop(capture: Path, blur: int, dark: float) -> Image.Image:
    im = Image.open(capture).convert("RGB").resize((W, H), Image.LANCZOS)
    im = im.filter(ImageFilter.GaussianBlur(blur))
    return Image.blend(im, Image.new("RGB", (W, H), NAVY), dark).convert("RGBA")


def rays(colour: tuple, centre: tuple[int, int], count: int = 14, alpha: int = 120) -> Image.Image:
    """Light rays in pixel steps, as the hatch reveal draws them."""
    cell = 16
    sw, sh = W // cell, H // cell + 1
    small = Image.new("RGBA", (sw, sh))
    px = small.load()
    cx, cy = centre[0] / cell, centre[1] / cell
    reach = math.hypot(sw, sh) * 0.62
    for y in range(sh):
        for x in range(sw):
            dx, dy = x + 0.5 - cx, y + 0.5 - cy
            wedge = (math.atan2(dy, dx) + math.pi) / (2 * math.pi) * count * 2
            fade = max(0.0, 1 - math.hypot(dx, dy) / reach)
            if int(wedge) % 2 == 0:
                px[x, y] = colour + (round(alpha * fade ** 0.7),)
    return small.resize((sw * cell, sh * cell), Image.NEAREST).crop((0, 0, W, H))


def glow(radius: int, colour: tuple, alpha: int) -> Image.Image:
    size = radius * 2
    m = Image.new("L", (size, size))
    ImageDraw.Draw(m).ellipse((radius * 0.25, radius * 0.25, radius * 1.75, radius * 1.75), fill=alpha)
    m = m.filter(ImageFilter.GaussianBlur(radius * 0.22))
    out = Image.new("RGBA", (size, size), colour + (0,))
    out.putalpha(m)
    return out


def centred(canvas: Image.Image, piece: Image.Image, x: float, y: float) -> None:
    canvas.alpha_composite(piece, (round(x - piece.width / 2), round(y - piece.height / 2)))


def sparkles(canvas: Image.Image, seed: int, count: int, box: tuple[int, int, int, int]) -> None:
    """Plus-shaped sparkles, the only kind the game has."""
    rng = random.Random(seed)
    d = ImageDraw.Draw(canvas)
    for _ in range(count):
        x, y = rng.randint(box[0], box[2]), rng.randint(box[1], box[3])
        arm, thick = rng.choice([(10, 4), (14, 6), (20, 8)])
        shade = rng.choice([(255, 255, 255, 255), (255, 236, 150, 255), (255, 170, 220, 255)])
        d.rectangle((x - arm, y - thick // 2, x + arm, y + thick // 2), fill=shade)
        d.rectangle((x - thick // 2, y - arm, x + thick // 2, y + arm), fill=shade)


def drop_shadow(piece: Image.Image, blur: int, alpha: float) -> Image.Image:
    shadow = Image.new("RGBA", piece.size, (4, 8, 30, 0))
    shadow.putalpha(piece.getchannel("A").filter(ImageFilter.GaussianBlur(blur)).point(lambda v: round(v * alpha)))
    return shadow


def card(rarity: str, key: str, name: str, text: str) -> Image.Image:
    """One level-up card as the draft shows it: body, banner with the name, icon tile, words."""
    out = Image.new("RGBA", (640, 1060))
    body = Image.open(CARDS / "cards" / f"{rarity}.png").convert("RGBA")
    out.alpha_composite(body, (121, 80))
    tile = Image.open(CARDS / "icons" / f"{key}.png").convert("RGBA").resize((310, 310), Image.LANCZOS)
    centred(out, tile, 320, 480)
    centred(out, label(text, 34, 290), 320, 760)
    banner = Image.open(CARDS / "banners_blank" / f"{rarity}.png").convert("RGBA")
    banner = banner.resize((620, round(620 * banner.height / banner.width)), Image.LANCZOS)
    centred(out, banner, 320, 200)
    centred(out, fit(name, 46, 330), 320, 168)
    return out


def level_up() -> Image.Image:
    im = backdrop(STORE / "thumb-2-fight.png", 14, 0.58)
    panel = Image.new("RGBA", (W, H))
    d = ImageDraw.Draw(panel)
    d.rounded_rectangle((215, 150, 1705, 1052), 34, fill=(226, 160, 36, 255))
    d.rounded_rectangle((233, 168, 1687, 1034), 22, fill=NAVY + (255,))
    d.rounded_rectangle((243, 178, 1677, 1024), 16, outline=(74, 144, 255, 255), width=5)
    im.alpha_composite(drop_shadow(panel, 18, 0.7))
    im.alpha_composite(panel)
    im.alpha_composite(rays((255, 60, 160), (960, 640), 12, 90).crop((248, 183, 1672, 1019)), (248, 183))
    hands = [
        ("legendary", "multishot", "MULTISHOT", "Fire extra arrows after each shot.", 505, 650, 0.74, 4),
        ("mythic", "dualbows", "DUAL BOWS", "A second bow. Twice the attack speed.", 1415, 650, 0.74, -4),
        ("mythic", "phoenixarrow", "PHOENIX ARROW", "Every 8th arrow is a phoenix that burns through everything.", 960, 640, 0.86, 0),
    ]
    for rarity, key, name, text, x, y, scale, turn in hands:
        one = card(rarity, key, name, text)
        one = one.resize((round(one.width * scale), round(one.height * scale)), Image.LANCZOS)
        one = one.rotate(turn, Image.BICUBIC, expand=True)
        if turn == 0:
            centred(im, glow(430, (255, 70, 170), 150), x, y)
        centred(im, drop_shadow(one, 14, 0.6), x + 8, y + 16)
        centred(im, one, x, y)
    sparkles(im, 11, 26, (270, 230, 1650, 1000))
    centred(im, headline([("LEVEL UP!", GOLD)], 200), 960, 128)
    return im


SKINS = [
    ("GladeSpiritBow", "GLADE SPIRIT BOW", 285, 690, 430),
    ("NorthernLight", "NORTHERN LIGHT", 615, 650, 480),
    ("NebulaBlade", "NEBULA BLADE", 960, 630, 600),
    ("BorealisFang", "BOREALIS FANG", 1305, 650, 480),
    ("PetalfallBlade", "PETALFALL BLADE", 1635, 690, 430),
]


def mythic_skins() -> Image.Image:
    im = backdrop(STORE / "thumb-1-lobby.png", 7, 0.55)
    im.alpha_composite(rays((255, 60, 160), (960, 640), 14, 150))
    for key, name, x, y, size in SKINS:
        weapon = Image.open(WEAPONS / f"{key}.png").convert("RGBA")
        weapon = weapon.resize((size, size), Image.LANCZOS).filter(ImageFilter.UnsharpMask(2, 60, 2))
        centred(im, glow(round(size * 0.62), (255, 90, 190), 170), x, y)
        centred(im, glow(round(size * 0.36), (255, 255, 255), 120), x, y)
        centred(im, drop_shadow(weapon, 12, 0.55), x + 6, y + 14)
        centred(im, weapon, x, y)
        centred(im, fit(name, 36, 286), x, y + size * 0.5 + 30)
    sparkles(im, 20, 34, (60, 300, 1860, 1010))
    centred(im, headline([("MYTHIC ", PINK), ("SKINS!", GOLD)], 215), 960, 150)
    return im


def main() -> None:
    global FONT
    if len(sys.argv) < 2 or not Path(sys.argv[1]).exists():
        raise SystemExit("usage: compose.py <path to a Fredoka One .ttf>")
    FONT = sys.argv[1]
    for name, build in (("t11-level-up-cards", level_up), ("t20-mythic-skins", mythic_skins)):
        build().convert("RGB").save(HERE / f"{name}.jpg", quality=90, subsampling=0)
        print(f"{name}.jpg")


if __name__ == "__main__":
    main()
