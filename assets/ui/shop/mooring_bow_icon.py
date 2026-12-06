"""Cut the Mooring Bow's picture (the Drowned Village's Uncommon bow, built in
Claude Design from Codex's single view because Tripo refused it, 2026-12-06)
out of `assets/concepts/blocky/weapons/skins/drowned/mooring_bow.png` the way
`frostpeak_icons.py` cuts the rest: grey keyed out from the border in,
trimmed, leaned TILT degrees right like every shop icon, 256 px.

    python -I assets/ui/shop/mooring_bow_icon.py

Writes assets/ui/shop/icons/MooringBow.png. Upload it and put its id in
`Config/ShopAssets`.
"""
import importlib.util
import pathlib

from PIL import Image

HERE = pathlib.Path(__file__).resolve().parent
REPO = HERE.parents[2]
spec = importlib.util.spec_from_file_location("bogheart_icons", HERE / "bogheart_icons.py")
cutter = importlib.util.module_from_spec(spec)
spec.loader.exec_module(cutter)


def main() -> None:
    art = REPO / "assets/concepts/blocky/weapons/skins/drowned/mooring_bow.png"
    cut = cutter.key_out(Image.open(art))
    cut = cut.crop(cut.getchannel("A").getbbox())
    cut = cut.rotate(-cutter.TILT, resample=Image.BICUBIC, expand=True)
    cutter.fit(cut).save(HERE / "icons" / "MooringBow.png")
    print("weapon MooringBow")


if __name__ == "__main__":
    main()
