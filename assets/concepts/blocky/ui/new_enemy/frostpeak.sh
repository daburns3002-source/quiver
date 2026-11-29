#!/bin/bash
# Area 6, Frostpeak Pass (2026-11-28): its NEW ENEMY! sheet, the sheet emptied, and the
# four enemies' pictures. Prompts follow p_bogheart.txt, p_blank_bog.txt and enemies/p_*.txt,
# as windswept.sh's do.
cd "$(dirname "$0")"
. ../../frostpeak/codex_gen.sh
ACT3=../../enemies/act3
FROST=../../frostpeak
AREA=../../arenas/area06_frostpeak_pass.jpg

sed -e 's/^AREA: .*/AREA: "FROSTPEAK PASS" - a frozen mountain pass: a pale-blue ice floor between white snow banks, walls of ice blocks capped with snow, snow-capped grey rocks, glowing ice crystals, a dark wooden gate with a blue tiled roof and warm lanterns. The banner is dark wood under a royal-blue tiled roof with snow lying on it and icicles hanging from it, a warm lantern at each end; the frame is ice-blue blocks capped with white snow and small ice crystals. Second reference image: the Frostpeak Pass area./' \
    -e 's/^ENEMY: .*/ENEMY: the Snow Sprite - third reference image (its model sheet): a floating snow-white voxel cube with six stepped snowflake arms, a bright blue diamond crystal in each arm tip, big square dark-blue eyes with glowing pale-blue centres, a tiny frown, three small blue diamonds on its forehead and a short tail of loose ice cubes. Draw it faithfully, in the blocky style, floating./' \
    -e 's/^ENEMY NAME: .*/ENEMY NAME: "SNOW SPRITE"/' \
    -e 's/^DESCRIPTION: .*/DESCRIPTION: "Its snowflakes chill you. A chilled hero walks slower!"/' \
    -e 's/sheet_bogheart_caverns_a.png/sheet_frostpeak_pass_a.png/' p_bogheart.txt > sheet_frostpeak_pass_a.prompt
gen sheet_frostpeak_pass_a.png sheet_frostpeak_pass_a.prompt -i ../end_victory.jpg -i "$AREA" -i $ACT3/snow_sprite.jpg
sed 's/blank_bogheart_caverns_raw.png/blank_frostpeak_pass_raw.png/' p_blank_bog.txt > blank_frostpeak_pass_raw.prompt
gen blank_frostpeak_pass_raw.png blank_frostpeak_pass_raw.prompt -i sheet_frostpeak_pass_a.png &

one() {
  name=$1; ref=$2; bg=$3; what=$4
  base=$( [ "$bg" = blue ] && echo enemies/p_common_blue.txt || echo enemies/p_common.txt )
  { sed '/^Creature:/,$d' "$base"; echo "Creature: $what"; echo "Save the image in the current directory as ${name}_raw.png"; } > "enemies/${name}_raw.prompt"
  (cd enemies && . ../../../frostpeak/codex_gen.sh && gen "${name}_raw.png" "${name}_raw.prompt" -i ../sheet_bogheart_caverns_a.png -i "../$ref")
}
one snow_sprite $ACT3/snow_sprite.jpg magenta "the Snow Sprite - see its model sheet: a floating snow-white cube with six stepped snowflake arms, a bright blue diamond crystal in each arm tip, big square dark-blue eyes with glowing pale-blue centres, a tiny frown, three small blue diamonds on its forehead and a short tail of loose ice cubes under it; floating." &
one yeti $ACT3/yeti.jpg magenta "the Yeti - see its model sheet: a squat shaggy snow ape, a mound of overlapping cream-white fur tufts, a dark slate-grey face with glowing pale-blue square eyes sunk under its fur brow, dark slate-grey hands and feet, holding a big pale ice-blue snowball against its chest in both hands." &
one frost_golem $ACT3/frost_golem.jpg magenta "the Frost Golem - see its model sheet: a heavy hunched golem of pale periwinkle blue-grey stone blocks with darker slate-blue joints, white-glowing square eyes in dark sockets, huge shoulders and oversized fists, bright sky-blue ice crystals growing from its shoulders, back, forearms and knees." &
one glacier_golem $FROST/glacier_golem_views.png magenta "the Glacier Golem - see its model sheet: a towering golem of pale periwinkle blue-grey stone blocks with darker slate-blue joints, white-glowing square eyes, a crown of three tall sky-blue ice crystals, thick white snow caps on its shoulders and feet, and big sky-blue ice crystals in a ridge down its back and plated over its forearms and fists; standing tall, fists clenched." &
wait
ls -la sheet_frostpeak_pass_a.png blank_frostpeak_pass_raw.png enemies/{snow_sprite,yeti,frost_golem,glacier_golem}_raw.png
