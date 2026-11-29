"""Cut the Frostpeak Pass' twenty weapon pictures out of Codex's single
views (`assets/concepts/blocky/weapons/skins/frostpeak/<name>.png`, each the
picture its Tripo model was made from, memory `weapon-pictures-are-2d`), the
way `bogheart_icons.py` cuts Bogheart's: grey keyed out from the border in,
trimmed, leaned TILT degrees right like every shop icon, 256 px. The
Assassin's five are two copies of the one dagger crossed in a V, as every
other area's daggers are (`new_dagger_icons.py`: the model is one dagger,
held in each hand).

    python -I assets/ui/shop/frostpeak_icons.py

Writes assets/ui/shop/icons/<Weapon>.png. Upload each and put its id in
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
spec = importlib.util.spec_from_file_location("new_dagger_icons", HERE / "new_dagger_icons.py")
daggers = importlib.util.module_from_spec(spec)
spec.loader.exec_module(daggers)

ART = REPO / "assets/concepts/blocky/weapons/skins/frostpeak"
WEAPONS = {
    "SnowpineBow": "snowpine_bow", "SnowspriteBow": "snowsprite_bow", "GlacierLongbow": "glacier_longbow",
    "YetiKingsBow": "yeti_kings_bow", "AuroraBow": "aurora_bow",
    "IcicleStaff": "icicle_staff", "FlurryStaff": "flurry_staff", "ShardheartStaff": "shardheart_staff",
    "FrozenHeartStaff": "frozen_heart_staff", "NorthernLight": "northern_light",
    "FrostbittenBlade": "frostbitten_blade", "YetiCleaver": "yeti_cleaver", "GolemshardBlade": "golemshard_blade",
    "AvalancheBlade": "avalanche_blade", "Glacierbreaker": "glacierbreaker",
    "IcePick": "ice_pick", "YetiClaw": "yeti_claw", "IcicleFang": "icicle_fang",
    "CrownshardDagger": "crownshard_dagger", "BorealisFang": "borealis_fang",
}
DAGGERS = {"IcePick", "YetiClaw", "IcicleFang", "CrownshardDagger", "BorealisFang"}


def main() -> None:
    out = HERE / "icons"
    for name, stem in WEAPONS.items():
        if name in DAGGERS:
            cutter.fit(daggers.crossed(daggers.single(ART / f"{stem}.png"))).save(out / f"{name}.png")
            print("daggers", name)
            continue
        cut = cutter.key_out(Image.open(ART / f"{stem}.png"))
        cut = cut.crop(cut.getchannel("A").getbbox())
        cut = cut.rotate(-cutter.TILT, resample=Image.BICUBIC, expand=True)
        cutter.fit(cut).save(out / f"{name}.png")
        print("weapon", name)


if __name__ == "__main__":
    main()
