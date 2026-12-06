"""Menu pictures for the Drowned Village's last three pets (2026-12-06), cut
the same way as Frostpeak Pass's (`frostpeak_icons.py`) from the Codex
sheet each Claude Design model was built from
(`assets/concepts/blocky/pets/drowned/`), so the picture matches the model:
the three-quarter front view, second in each sheet's top row.

    python -I assets/ui/pets/drowned_icons.py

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

SHEETS = REPO / "assets/concepts/blocky/pets/drowned"
#: the three-quarter front view of a 1672 x 941 sheet, above its label
PETS = {
    "DockOtter": ("01_dock_otter_views.png", (430, 90, 810, 470)),
    "ReedDuck": ("02_reed_duck_views.png", (430, 90, 810, 470)),
    "TollPrince": ("11_toll_prince_views.png", (430, 90, 810, 470)),
}


def main() -> None:
    out = HERE / "icons"
    out.mkdir(parents=True, exist_ok=True)
    for name, (source, box) in PETS.items():
        img = Image.open(SHEETS / source).crop(box)
        cutter.fit(windswept.largest(cutter.key_out(img))).save(out / f"{name}.png")
        print("pet", name)


if __name__ == "__main__":
    main()
