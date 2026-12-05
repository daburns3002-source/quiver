"""Writes the Codex prompts for the 24 card evolutions' own icons (owner,
2026-12-05: "the mythic evolutions need new icons as well", then "All 24";
docs/EVOLUTIONS.md), one `<icon>.prompt.txt` each, in the words the earlier
card batches were asked for, and the script that draws them. Each shows the
pair fused into one picture with a gold glow; every one sits on the
Legendary tile, as every evolution is a gold card.

    python -I assets/concepts/blocky/ui/cards/evolution_cards_prompts.py
    bash assets/concepts/blocky/ui/cards/evolution_cards_2026_12_05.sh
    python -I assets/ui/glow_toy_cards/compose_icon.py <icon> legendary
"""

import pathlib

HERE = pathlib.Path(__file__).resolve().parent

HEAD = (
    "Use case: a 2D game upgrade-card icon for a children's blocky voxel game. Generate ONE square "
    "1024x1024 image: a single icon centred on a FLAT, PURE MAGENTA background (#FF00FF) everywhere, "
    "no tile, no frame, no border, no text or letters, no shadow on the background. Copy EXACTLY the "
    "style of the attached reference icons: chunky pixel-voxel 3D built from small cubes, soft "
    "top-left light, a thick dark navy outline round every piece. Make it BIG, BOLD and SIMPLE, "
    "filling about 85% of the image, few details, clearly readable when shrunk to 48 px. Use NO "
    "magenta or hot pink in the icon itself. It is an EVOLVED card, two cards fused into a stronger "
    "one: give the subject a warm GOLD glow, with a few small gold sparkle cubes around it (each "
    "sparkle with its own navy outline, all on the magenta). Subject: "
)

# icon: what to draw
CARDS = {
    "starburstvolley": (
        "STARBURST VOLLEY, diagonal arrows that each explode. Three chunky voxel ARROWS flying up "
        "and out in a fan (one up-left, one straight up, one up-right), each arrow tip bursting "
        "into a bright orange-and-gold STAR-SHAPED EXPLOSION of cubes."
    ),
    "sunfirephoenix": (
        "SUNFIRE PHOENIX, a white-gold phoenix. A big chunky voxel PHOENIX BIRD with its wings "
        "spread wide, its body WHITE-GOLD and pale yellow fire cubes, the wing tips bright gold, "
        "and a trail of white-gold flame cubes behind it."
    ),
    "eventhorizon": (
        "EVENT HORIZON, a huge black hole that drags everything in. A big black cube sphere in the "
        "centre with a WIDE glowing ring of purple and gold cubes round it like a planet's ring, "
        "and small purple cubes being pulled in along two spiral arms."
    ),
    "deepfreeze": (
        "DEEP FREEZE, enemies frozen solid. A chunky voxel round GREEN SLIME with a surprised face "
        "trapped INSIDE a big see-through pale-blue ICE BLOCK made of cubes, white frost crystals "
        "on its corners, and a small blue snowflake orb beside it."
    ),
    "steeltempest": (
        "STEEL TEMPEST, a spin that flings three swords. Three chunky voxel SWORDS with ruby-red "
        "hilts and silver blades flying outward in a three-pointed star round a white whirlwind "
        "swirl of cubes in the centre."
    ),
    "earthsplitter": (
        "EARTHSPLITTER, a slam whose crack erupts. A big chunky voxel SWORD stabbed point-down into "
        "brown ground, a long jagged glowing ORANGE MAGMA CRACK running away from it, and rocks "
        "and orange lava cubes erupting upward out of the crack."
    ),
    "hemorrhage": (
        "HEMORRHAGE, a critical hit bursts every wound open. Two crossed chunky voxel DAGGERS with "
        "dark purple hilts over a big deep-RED BURST of round red droplet cubes flying outward in a "
        "star."
    ),
    "bladehalo": (
        "BLADE HALO, ghost daggers flung outward. A ring of six glowing pale-cyan GHOST DAGGERS made "
        "of cubes circling in a halo, each pointing outward, and two more flying out from the "
        "ring."
    ),
    "arrowstorm": (
        "ARROW STORM, a huge rain of arrows. A small dark-grey storm CLOUD of cubes at the top with "
        "MANY chunky voxel ARROWS (about eight) raining straight down from it onto a red-and-gold "
        "target ring on the ground."
    ),
    "deadeye": (
        "DEADEYE, every third shot a sure critical hit. A big chunky voxel red-and-white BULLSEYE "
        "TARGET with a golden ARROW struck dead in its centre, and a bright yellow star-burst of "
        "cubes where it hit."
    ),
    "spectrallegion": (
        "SPECTRAL LEGION, two ghost archers. A chunky voxel wooden BOW drawn with an arrow in the "
        "middle, and two see-through pale-cyan GHOST BOWS one either side of it, each with its own "
        "ghostly arrow, all pointing up."
    ),
    "twinturrets": (
        "TWIN TURRETS, two magic crystals that cast. Two tall chunky voxel diamond-shaped PURPLE "
        "CRYSTALS standing side by side, each with a small gold heart cube inside it and a glowing "
        "violet orb flying up from its tip."
    ),
    "stormseeker": (
        "STORM SEEKER, seeking orbs whose hits arc on. A big glowing violet magic ORB with one big "
        "EYE on it, and three jagged yellow LIGHTNING bolts of cubes arcing out from it."
    ),
    "orbitnova": (
        "ORBIT NOVA, many orbs circling. A small bright gold star in the middle with FOUR glowing "
        "violet and blue ORBS circling it on a thin gold ring of cubes."
    ),
    "stasisfield": (
        "STASIS FIELD, a wide field where time crawls. A chunky voxel golden HOURGLASS standing in "
        "the middle of a wide flat glowing TEAL CIRCLE on the ground, with small teal cubes round "
        "the circle's edge like the ticks of a clock."
    ),
    "prismcascade": (
        "PRISM CASCADE, an orb that bursts into many seeking shards. A big chunky voxel clear "
        "crystal PRISM in the centre with ten small bright SHARDS of cubes (red, orange, yellow, "
        "green, cyan, blue, violet) flying outward from it along curving lines."
    ),
    "meteorshower": (
        "METEOR SHOWER, meteors falling again and again. THREE chunky voxel orange-and-brown "
        "METEORS of cubes falling diagonally from the top right towards the bottom left, each with "
        "a long flaming orange-and-yellow tail of cubes."
    ),
    "warfrenzy": (
        "WAR FRENZY, battle cries that stack high. A chunky voxel red-and-gold WAR HORN blowing big "
        "yellow SOUND WAVES of cubes, with a tall stack of small red up-arrow cubes beside it."
    ),
    "mirrorguard": (
        "MIRROR GUARD, shots knocked down fly back. A big chunky voxel round silver SHIELD with a "
        "shiny mirror face, two red enemy SHOTS bouncing off it and flying back out, with curved "
        "white motion lines of cubes."
    ),
    "guillotine": (
        "GUILLOTINE, a blow that finishes a badly hurt enemy. A big chunky voxel silver AXE blade "
        "swinging down with a glowing red edge, over a short red HEALTH BAR of cubes that is "
        "nearly empty and cracking."
    ),
    "spiritlegion": (
        "SPIRIT LEGION, risen sword spirits. Four glowing pale-blue ghostly SWORDS made of cubes "
        "floating point-down in a fan, each with a soft white glow and wisps of spirit cubes "
        "beneath it."
    ),
    "soulreaper": (
        "SOUL REAPER, a kill brings the next swing at once and heals. A chunky voxel dark SCYTHE "
        "with a curved silver blade, three small green-and-white SOUL WISPS of cubes floating up "
        "from its blade, and a small red heart cube."
    ),
    "assassinate": (
        "ASSASSINATE, the marked enemy struck from any side. A big glowing purple MARK sigil (a "
        "diamond with a dot in it) floating in the middle, with two chunky voxel DAGGERS striking "
        "at it from opposite sides."
    ),
    "soulweb": (
        "SOUL WEB, hits link many enemies. A glowing cyan soul FLAME in the middle with five thin "
        "glowing cyan chains of cubes spreading out from it to five small round green slimes round "
        "it."
    ),
}


def main() -> None:
    for name, what in CARDS.items():
        (HERE / f"{name}.prompt.txt").write_text(HEAD + what + "\n", encoding="utf-8", newline="\n")
    script = """#!/usr/bin/env bash
# The 24 card evolutions' own icons (2026-12-05, docs/EVOLUTIONS.md): one Codex
# draw each on flat magenta, in the set's style, the prompt beside it
# (evolution_cards_prompts.py writes the prompts).
# Then: python -I assets/ui/glow_toy_cards/compose_icon.py <icon> legendary
cd "$(dirname "$0")" || exit 1
REFS="-i ../../../../ui/glow_toy_cards/icons_transparent/rainofarrows.png -i ../../../../ui/glow_toy_cards/icons_transparent/gravitywell.png"
one() {
	name="$1"
	[ -f "${name}_raw.png" ] && return 0
	{ cat "${name}.prompt.txt"; printf '\\n\\nSave the image in the current directory as %s_raw.png\\n' "$name"; } \\
		| timeout 900 codex exec $REFS --skip-git-repo-check > "${name}.log" 2>&1
	ls -la "${name}_raw.png"
}
export -f one
export REFS
printf '%s\\n' """ + " ".join(CARDS) + """ \\
	| tr ' ' '\\n' | xargs -P 4 -I{} bash -c 'one {}'
"""
    (HERE / "evolution_cards_2026_12_05.sh").write_text(script, encoding="utf-8", newline="\n")


if __name__ == "__main__":
    main()
