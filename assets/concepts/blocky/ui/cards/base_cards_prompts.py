"""Writes the Codex prompts that redraw the card icons still in the old flat
pixel style in the set's chunky voxel style (owner, 2026-12-05: "update icons
for upgrades", then "Yes" to redrawing them like the 24 evolved cards'), one
`<icon>.prompt.txt` each. The old icon goes in as the subject, two of the
set's voxel icons as the style. Benched cards (never dealt) are left.

    python -I assets/concepts/blocky/ui/cards/base_cards_prompts.py
    bash assets/concepts/blocky/ui/cards/base_cards_2026_12_05.sh
    python -I assets/ui/glow_toy_cards/compose_icon.py <icon> <rarity>
"""

import pathlib

HERE = pathlib.Path(__file__).resolve().parent

HEAD = (
    "Use case: a 2D game upgrade-card icon for a children's blocky voxel game. Generate ONE square "
    "1024x1024 image: a single icon centred on a FLAT, PURE MAGENTA background (#FF00FF) everywhere, "
    "no tile, no frame, no border, no text or letters, no shadow on the background. Copy EXACTLY the "
    "style of the FIRST TWO attached reference icons: chunky pixel-voxel 3D built from small cubes, "
    "soft top-left light, a thick dark navy outline round every piece. Make it BIG, BOLD and SIMPLE, "
    "filling about 85% of the image, few details, clearly readable when shrunk to 48 px. Use NO "
    "magenta or hot pink in the icon itself. No gold glow and no sparkles. The LAST attached image is "
    "this card's OLD flat icon: keep its subject, its idea and its main colours, rebuilt in the new "
    "chunky voxel style. Subject: "
)

#: icon file name, rarity tile, the old icon (for the batch script), the card, what it does
CARDS = [
    ("ricochet", "epic", "icons_transparent/ricochet.png", "RICOCHET", "Arrows bounce to a nearby enemy."),
    ("frontarrow", "epic", "icons_transparent/frontarrow.png", "FRONT ARROW", "Fire extra arrows beside the first. Extras deal 40% damage."),
    ("doubleshot", "rare", "icons_transparent/doubleshot.png", "DOUBLE SHOT", "Fire a narrow spread. Extra arrows deal 40% damage."),
    ("reararrow", "uncommon", "icons_transparent/reararrow.png", "REAR ARROW", "Also fire an arrow behind you."),
    ("sidearrow", "uncommon", "icons_transparent/sidearrow.png", "SIDE ARROW", "Also fire arrows to your left and right."),
    ("bouncywall", "uncommon", "icons_transparent/bouncywall.png", "BOUNCY WALL", "Arrows bounce off walls."),
    ("dualbows", "mythic", "icons_transparent/dualbows.png", "DUAL BOWS", "A second bow. Twice the attack speed."),
    ("strength", "common", "icons_transparent/strength.png", "STRENGTH", "Raise attack damage."),
    ("intellect", "common", "icons/intellect.png", "INTELLECT", "Raise spell damage."),
    ("blaze", "rare", "icons_transparent/blaze.png", "BLAZE", "Your hits set enemies on fire."),
    ("soulchain", "legendary", "icons_transparent/soulchain.png", "SOUL CHAIN", "Hits link nearby enemies to share damage."),
    ("lightfoot", "common", "icons_transparent/lightfoot.png", "LIGHTFOOT", "Move faster."),
    ("vitality", "common", "icons_transparent/vitality.png", "VITALITY", "Raise max HP."),
    ("bloodthirst", "rare", "icons_transparent/bloodthirst.png", "BLOODTHIRST", "Heal a little on every kill."),
    ("heal", "common", "icons_transparent/heal.png", "HEAL", "Restore some of your health now."),
    ("quickhands", "common", "icons_transparent/quickhands.png", "QUICK HANDS", "Swing faster."),
    ("cleave", "uncommon", "icons_transparent/cleave.png", "CLEAVE", "Your swing is wider."),
    ("longreach", "uncommon", "icons_transparent/longreach.png", "LONG REACH", "Strike from further away."),
    ("heavyblade", "rare", "icons_transparent/heavyblade.png", "HEAVY BLADE", "Your slam, the third blow, hits harder."),
    ("execute", "legendary", "icons_transparent/execute.png", "EXECUTE", "Blows hit harder on badly hurt enemies."),
    ("whirlwind", "epic", "icons/whirlwind.png", "WHIRLWIND", "Every few swings, spin and hit everything around you."),
    ("shockwave", "rare", "icons/shockwave.png", "SHOCKWAVE", "Your slam sends a wave rolling forward along the ground."),
    ("battlecry", "legendary", "icons/battlecry.png", "BATTLE CRY", "Each kill quickens your swings for a few seconds, stacking."),
    ("parry", "epic", "icons/parry.png", "PARRY", "Your swings knock enemy shots out of the air."),
    ("biggerorbs", "common", "icons_transparent/biggerorbs.png", "BIGGER ORBS", "Your orbs' blast is larger."),
    ("manaflow", "common", "icons_transparent/manaflow.png", "MANA FLOW", "Cast faster."),
    ("twincast", "rare", "icons_transparent/twincast.png", "TWIN CAST", "Cast extra orbs beside the first. Extras deal 40% damage."),
    ("arcaneecho", "rare", "icons_transparent/arcaneecho.png", "ARCANE ECHO", "Repeat each cast. Echoes deal 40% damage."),
    ("spellpierce", "rare", "icons_transparent/spellpierce.png", "SPELL PIERCE", "Orbs pass through enemies."),
    ("chainlightning", "epic", "icons_transparent/chainlightning.png", "CHAIN LIGHTNING", "A hit arcs on to the next enemy."),
    ("meteor", "mythic", "icons_transparent/meteor.png", "METEOR", "Every 5th cast calls down a meteor on the target."),
    ("earthbreaker", "mythic", "icons_transparent/earthbreaker.png", "EARTHBREAKER", "Your dash ends in a leaping slam; the cracked ground erupts for 3s."),
    ("piercing", "epic", "icons_transparent/piercing.png", "PIERCING SHOT", "Arrows pass through enemies."),
    ("blast", "epic", "icons_transparent/blast.png", "BLAST ARROWS", "Arrows explode on impact."),
    ("homing", "legendary", "icons_transparent/homing.png", "TRACKING EYE", "Orbs curve toward the nearest enemy."),
]

if __name__ == "__main__":
    for icon, _rarity, _old, name, what in CARDS:
        (HERE / f"{icon}.prompt.txt").write_text(f"{HEAD}{name}: {what}", encoding="utf-8")
    print(f"wrote {len(CARDS)} prompts")
