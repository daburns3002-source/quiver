"""Frostpeak Pass's twenty weapons (docs/FROSTPEAK-PASS.md), one Codex front
view each: the weapon's picture and Tripo's input. Writes <name>.txt; run.sh
sends them. Bows are asked for as toy props (Codex's filter refused bows asked
for as weapons, 2026-11-18); every bowstring is one thick bar."""
import pathlib

HERE = pathlib.Path(__file__).parent
AREA = ("Frostpeak Pass: a frozen mountain pass. Pale ice blue, snow white, slate blue-grey stone, "
        "dark wood, royal blue, and the Yeti King's gold with glowing pale-blue ice crystals.")
KIND = {
    "bow": ("an archery bow", "a toy prop from our children's blocky voxel game, an archery bow",
            "ONE single bow only, shown flat side-on, upright, its limbs up and down and its string on the right, "
            "drawn as ONE thick straight bar from tip to tip (as thick as the grip, never a thin line), with no arrow on it"),
    "staff": ("a magic staff", "a magic staff from our children's blocky voxel game",
              "ONE single staff only, shown flat side-on, upright, its head at the top and its foot at the bottom"),
    "blade": ("a sword", "a sword from our children's blocky voxel game",
              "ONE single sword only, shown flat side-on, upright with the blade pointing up"),
    "dagger": ("a dagger", "a dagger from our children's blocky voxel game",
               "ONE single dagger only (not a pair), shown flat side-on, upright with the blade pointing up. "
               "A short one-handed dagger: the blade about twice the length of the handle, a small crossguard, "
               "a wrapped grip and a pommel"),
}
WEAPONS = [
    ("snowpine_bow", "bow", "SNOWPINE BOW (Uncommon)", "pale pine-wood limbs with stepped edges and a dusting of white snow on their tips, a royal-blue cloth wrap round the grip"),
    ("snowsprite_bow", "bow", "SNOWSPRITE BOW (Rare)", "snow-white limbs shaped like the arms of a snowflake, small pale-blue crystal diamonds set along them and at the tips, a white grip"),
    ("glacier_longbow", "bow", "GLACIER LONGBOW (Epic)", "tall limbs of clear pale-blue ice blocks with glowing cyan tips, a slate blue-grey stone grip"),
    ("yeti_kings_bow", "bow", "YETI KING'S BOW (Legendary)", "limbs of snow-white blocky fur banded in gold, tall pale-blue ice-crystal tips, a gold grip with a glowing blue ice heart, a soft gold glow"),
    ("aurora_bow", "bow", "AURORA BOW (Mythic)", "limbs of glowing aurora ribbon shading from green through pink to violet, a clear ice grip with a white star gem, a bright glow"),
    ("icicle_staff", "staff", "ICICLE STAFF (Uncommon)", "a pale pine-wood shaft with a rope wrap, topped by one big clear pale-blue icicle pointing up"),
    ("flurry_staff", "staff", "FLURRY STAFF (Rare)", "a snow-white shaft topped by a six-armed white snowflake with a pale-blue crystal diamond at its heart"),
    ("shardheart_staff", "staff", "SHARDHEART STAFF (Epic)", "a slate blue-grey stone shaft whose stone fingers grip a glowing blue ice heart at the top, small ice crystals growing up the shaft"),
    ("frozen_heart_staff", "staff", "FROZEN HEART STAFF (Legendary)", "a snow-white shaft with gold bands, a small gold crown at the top holding a big glowing blue ice heart, a soft gold glow"),
    ("northern_light", "staff", "NORTHERN LIGHT (Mythic staff)", "a clear ice shaft topped by a white four-point ice star floating inside a ring of glowing aurora light, green through pink to violet, a bright glow"),
    ("frostbitten_blade", "blade", "FROSTBITTEN BLADE (Uncommon)", "a steel-grey stepped blade rimed with white frost along its edge, a dark wood crossguard and a white fur-wrapped grip"),
    ("yeti_cleaver", "blade", "YETI CLEAVER (Rare)", "a broad slate blue-grey stone cleaver blade, a thick white fur crossguard and a dark leather grip"),
    ("golemshard_blade", "blade", "GOLEMSHARD BLADE (Epic)", "a broad blade made of one big glowing sky-blue ice crystal, a pale blue-grey stone crossguard and hilt"),
    ("avalanche_blade", "blade", "AVALANCHE BLADE (Legendary)", "a broad snow-white blade with a pale-blue ice-crystal edge, a gold crossguard shaped like a small crown, a white fur grip, a soft gold glow"),
    ("glacierbreaker", "blade", "GLACIERBREAKER (Mythic)", "a huge greatsword whose blade is glowing glacier ice with aurora green and pink light inside it, a gold crossguard with a white star gem, a bright glow"),
    ("ice_pick", "dagger", "ICE PICK (Uncommon)", "a short steel-grey pointed pick blade, a white fur-wrapped grip and a small dark wood pommel"),
    ("yeti_claw", "dagger", "YETI CLAW (Rare)", "a curved slate blue-grey claw blade set in a white fur cuff, a dark leather grip"),
    ("icicle_fang", "dagger", "ICICLE FANG (Epic)", "a long clear pale-blue icicle blade with a glowing cyan core, a slate stone crossguard and a white grip"),
    ("crownshard_dagger", "dagger", "CROWNSHARD DAGGER (Legendary)", "a tall pale-blue ice-crystal blade, a gold crown-shaped crossguard and a gold grip with a blue gem pommel, a soft gold glow"),
    ("borealis_fang", "dagger", "BOREALIS FANG (Mythic)", "a glowing crystal blade shading from aurora green through pink to violet, a gold snowflake crossguard and a white grip, a bright glow"),
]
for name, kind, title, look in WEAPONS:
    what, prop, view = KIND[kind]
    text = (
        f"Generate ONE square image at the highest resolution available and save it in the current directory as {name}.png\n\n"
        f"Image 1 is a style reference for our game's items like this ({what}): match its blocky voxel style, chunky proportions and finish, "
        f"but NOT its design or colours. Image 2 is the area this one belongs to: match its palette and materials, not its shapes.\n"
        f"Draw {prop} for {AREA}\n"
        f"{title}: {look}.\n"
        f"View: {view}, straight-on camera, no perspective, centred, filling about 85 percent of the image. "
        "Simple chunky blocks, no fine filigree. No hands, no character. This image is the item's in-game picture and will be turned into a 3D model.\n"
        "Plain flat light-grey background, no scenery, no ground, no shadow, no text, no labels, no particles. Even soft lighting.\n"
    )
    (HERE / f"{name}.txt").write_text(text, encoding="utf-8", newline="\n")
    print(name, kind)
