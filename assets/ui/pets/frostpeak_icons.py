"""Menu pictures for Frostpeak Pass's eight pets (2026-11-28), cut the same
way as the Windswept Cliffs' (`windswept_icons.py`) from the Codex art each
model is built from (`assets/concepts/blocky/pets/frostpeak/`), so the
picture matches the model: the big three-quarter view on the left of each
model sheet, and the Frost Wilf's whole recolour of the Glowcap Wilf.

    python -I assets/ui/pets/frostpeak_icons.py

Writes assets/ui/pets/icons/<Pet>.png, 256 px. Upload each and put its id
in `Config/GearAssets.pets`.
"""
import importlib.util
import pathlib

from PIL import Image

HERE = pathlib.Path(__file__).resolve().parent
REPO = HERE.parents[2]


def _load(name: str, path: pathlib.Path):
    spec = importlib.util.spec_from_file_location(name, path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


cutter = _load("bogheart_icons", REPO / "assets/ui/shop/bogheart_icons.py")
windswept = _load("windswept_icons", HERE / "windswept_icons.py")

SHEETS = REPO / "assets/concepts/blocky/pets/frostpeak"
#: the big view: the left part of a 1672 x 941 sheet, short of the small views
PETS = {
    "SnowStoat": ("01_snow_stoat_views.png", (0, 0, 780, 941)),
    "FloePup": ("02_floe_pup_views.png", (0, 0, 800, 941)),
    "Snowbud": ("03_snowbud_views.png", (0, 0, 690, 941)),
    "Tuskling": ("04_tuskling_views.png", (0, 0, 650, 941)),
    "MiniMammoth": ("05_mini_mammoth_views.png", (0, 0, 730, 941)),
    "FrostWilf": ("06_frost_wilf_glowcap.png", None),
    "Rimeling": ("07_rimeling_views.png", (0, 0, 650, 941)),
    "AuroraDrake": ("08_aurora_drake_views.png", (0, 0, 900, 941)),
}


def main() -> None:
    out = HERE / "icons"
    out.mkdir(parents=True, exist_ok=True)
    for name, (source, box) in PETS.items():
        img = Image.open(SHEETS / source)
        if box:
            img = img.crop(box)
        cutter.fit(windswept.largest(cutter.key_out(img))).save(out / f"{name}.png")
        print("pet", name)


if __name__ == "__main__":
    main()
