"""Recolour the shared vortex sheet for an area portal.

    python -I vortex_recolour.py

Every portal's vortex is the same 16-frame sheet (`Config/Lobby.portalVortex`)
in six colours: three shades from the rim inward, the glow, a pale band and
the white-hot heart. This maps Mossy Glade's six onto each area's own,
taken from its Claude Design build's vortex (`portal_bundle.py` prints them).
The glow is also the area's `glow` in `Config/Lobby.portalModels`.
"""
import pathlib

import numpy as np
from PIL import Image

HERE = pathlib.Path(__file__).parent
SOURCE = HERE / "vortex_mossy_glade.png"

# rim, shade, inner, glow, pale, heart (sRGB)
PALETTES = {
    "ember_mines": [(150, 52, 10), (196, 80, 16), (236, 116, 26), (255, 160, 48), (255, 228, 170), (255, 255, 255)],
    "obsidian_forge": [(120, 14, 10), (170, 22, 16), (215, 32, 22), (255, 64, 40), (255, 196, 150), (255, 255, 255)],
    "shattered_kingdom": [(82, 14, 150), (122, 22, 208), (160, 40, 240), (200, 96, 255), (240, 200, 255), (255, 255, 255)],
    "void_rift": [(46, 13, 120), (73, 22, 156), (138, 34, 230), (224, 61, 255), (255, 176, 255), (255, 255, 255)],
}

pixels = np.array(Image.open(SOURCE).convert("RGBA"))
colours = np.unique(pixels[..., :3].reshape(-1, 3), axis=0)
# Mossy Glade's six, darkest first: its order on the sheet from rim to heart.
order = sorted((tuple(int(v) for v in c) for c in colours), key=sum)
assert len(order) == 6, order
for area, palette in PALETTES.items():
    out = pixels.copy()
    for old, new in zip(order, palette):
        hit = np.all(pixels[..., :3] == old, axis=-1)
        out[hit, :3] = new
    Image.fromarray(out).save(HERE / f"vortex_{area}.png", optimize=True)
    print(area, "written")
