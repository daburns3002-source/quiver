#!/bin/bash
# Frostpeak Pass (area 6, 2026-11-28): the turnaround sheets Claude Design builds from
# that the blocky art did not have yet (docs/FROSTPEAK-PASS.md): Rimeheart's views, and
# the Glacier Golem, the area's elite, drawn from the Frost Golem's sheet.
cd "$(dirname "$0")"
. ./codex_gen.sh
B=/c/Dev/ArcheroRoblox/assets/concepts/blocky
cat > rimeheart_views.txt <<E
Generate ONE wide 16:9 image at the highest resolution available and save it in the current directory as boss08_rimeheart_views.png

Image 1 is our boss RIMEHEART, THE YETI KING, a massive blocky voxel yeti. Image 2 shows the layout we want for a boss character sheet (NOT its character or colours).
Draw Rimeheart exactly as in image 1: same blocky stepped-cube style, same snow-white blocky fur, slate blue-grey face, fists and toes, two small ivory tusks, glowing pale-blue eyes under a heavy white brow, a gold crown set with tall pale-blue ice crystals, gold pauldrons, bracers and belt with ice-crystal studs and a dark-blue loincloth hung with ice crystals, and a big glowing blue ice heart set in the middle of his chest inside a ring of small crystals. He stands upright on two thick legs with both arms hanging at his sides, fists closed, NO snowball in his hands.
Lay it out as a model sheet: a large three-quarter front view on the left, and smaller FRONT, SIDE (facing right), BACK and TOP views on the right, all the same pose and size, plus a small palette row.
Plain flat light-grey background, no scenery, no snow, no ground, no shadow, no text, no labels. Even soft lighting.
E
cat > glacier_golem_views.txt <<E
Generate ONE wide 16:9 image at the highest resolution available and save it in the current directory as glacier_golem_views.png

Image 1 is our enemy the FROST GOLEM, a blocky voxel stone golem grown over with ice crystals. Draw its bigger elite cousin, the GLACIER GOLEM, in exactly the same blocky stepped-cube style and layout: the same pale periwinkle blue-grey stone blocks with darker blue joints, the same white-glowing square eyes in dark sockets and the same bright sky-blue ice crystals, but taller and broader in the shoulders, with a crown of three tall pale-blue ice crystals on its head, a whole ridge of big ice crystals down its back and over both shoulders, thicker crystal-plated forearms and fists, and frost-white snow caps on its shoulders and feet.
Lay it out as a model sheet: a large three-quarter front view on the left, and smaller FRONT, SIDE (facing right) and BACK views on the right, all the same pose and size, plus a small palette row.
Every limb clearly separate from the body, everything attached, nothing floating. This sheet will be turned into a 3D model.
Plain flat light-grey background, no scenery, no snow, no ground, no shadow, no text, no labels. Even soft lighting.
E
gen boss08_rimeheart_views.png rimeheart_views.txt -i $B/boss08_rimeheart.jpg -i $B/boss01_king_bloblin_views.png &
gen glacier_golem_views.png glacier_golem_views.txt -i $B/enemies/act3/frost_golem.jpg &
wait
ls -la *.png
