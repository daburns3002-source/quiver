#!/bin/bash
# Area 6, Frostpeak Pass (2026-11-28): reference pictures for its eight pets
# (docs/FROSTPEAK-PASS.md). Seven model sheets for Claude Design, styled after the
# Briar Lynx's sheet; the Frost Wilf as a recolour of the Glowcap Wilf, for Tripo.
cd "$(dirname "$0")"
. ../../frostpeak/codex_gen.sh
STYLE=/c/Dev/ArcheroRoblox/assets/concepts/blocky/pets/thornwood/09_briar_lynx_views.png
GLOWCAP=/c/Dev/ArcheroRoblox/assets/concepts/blocky/pets/bogheart/06_glowcap_wilf_sock.png
WORLD="It lives in Frostpeak Pass: a frozen mountain pass of pale-blue ice and white snow, walls of ice blocks capped with snow, snow-capped grey rocks, glowing ice crystals, dark wooden gates with blue roofs and warm lanterns."
sheet() {
  out=$1; what=$2
  cat > "$out.txt" <<E
Generate ONE wide 16:9 image at the highest resolution available and save it in the current directory as $out.png

Image 1 is a style and layout reference for our game's pet model sheets: match its blocky voxel style, chunky cube proportions, cute face and finish, and its layout (one big three-quarter view on the left, smaller FRONT, SIDE and BACK views on the right, all the same pose and size, and a small palette row), but NOT its animal or colours. Draw a new pet: $what
$WORLD
Every limb clearly separate from the body, everything attached, nothing floating except what is listed. This sheet will be turned into a 3D model.
Plain flat light-grey background, no scenery, no ground, no shadow, no text, no labels. Even soft lighting.
E
  gen "$out.png" "$out.txt" -i "$STYLE"
}
sheet 01_snow_stoat_views "SNOW STOAT (Common): a small snow-white cube stoat, a weasel and NOT a cat: a long, low, slender body like a ferret, twice as long as it is tall, on four very short legs, a small flat head with a pointed wedge snout, tiny low rounded ears on the sides of its head (no tall pointed ears), small round black bead eyes, a small black nose, a long straight tail with a black tip, and a pair of red earmuffs over its head." &
sheet 02_floe_pup_views "FLOE PUP (Common): a round chunky snow-white cube seal pup lying on its belly, big round black eyes, a small black nose with whisker dots, two short grey front flippers and a grey tail flipper, and a small pale-blue ice cube balanced on its nose." &
sheet 03_snowbud_views "SNOWBUD (Uncommon): a tiny living snowman made of two stacked white cubes, a cube head with coal-black eyes and smile, an orange carrot nose, two brown twig arms, a blue bucket hat, red mittens on the twig hands and a short red scarf." &
sheet 04_tuskling_views "TUSKLING (Rare): a chubby grey-brown cube walrus pup sitting up on its front flippers, a wide cream whisker muzzle with dark whisker dots, two big ivory tusks pointing down, small dark eyes, a short tail flipper, and a knitted pale-blue bobble hat with a white bobble." &
wait
sheet 05_mini_mammoth_views "MINI MAMMOTH (Epic): a shaggy chestnut-brown cube woolly mammoth calf on four thick legs, a short blocky trunk curling up at its tip, two curled ivory tusks, small ears, a shaggy tuft of darker fur on its head with a cap of white snow on top, and a royal-blue blanket over its back with one white snowflake on each side." &
sheet 07_rimeling_views "RIMELING (Legendary): a round chunky baby yeti, heir to Rimeheart the Yeti King: snow-white blocky fluff, a slate blue-grey face, hands and feet, big glowing pale-blue eyes, two tiny ivory tusks, a tiny gold crown with one pale-blue ice crystal, a small glowing blue ice heart on its chest, hugging a round white snowball in both arms. A soft gold glow outline around it." &
sheet 08_aurora_drake_views "AURORA DRAKE (Mythic): a small majestic cube dragon of crystal ice, the rarest pet of the pass: a white and ice-blue body on four short legs, a long tail ending in an ice crystal, two short ice-crystal horns with a little four-point star of light floating between them, two spread wings whose membranes shade from aurora green through pink to violet, glowing pale-green rune stripes along its sides, big bright eyes. A soft green-to-pink aurora glow outline around it." &
wait
cat > 06_frost_wilf_glowcap.txt <<E
Generate ONE square image at the highest resolution available and save it in the current directory as 06_frost_wilf_glowcap.png

Image 1 is our GLOWCAP WILF pet. Draw exactly the same blocky wolf pup: same shape, proportions, pose, view and style, same big head with tall wedge ears, same stepped mask band across the eyes, same spiky cheek ruff and square muzzle, same eyes, same gold collar and gold leaf tag, same chunky body and L-shaped upturned tail, same toe-lined paws, and the same Wilf marking (its FRONT RIGHT leg, on the LEFT of the picture, has a long light sock up to the body; the front left leg only a short light paw). Only recolour it and swap the back decoration, as the FROST WILF:
- the bog-purple fur becomes ice blue (#8FCBF5); the cream parts become snow white (#F7FBFF);
- the moss-green mask band, ear insides and back-leg feet become: pale icy cyan (#CFF1FF) mask band and ear insides, snow-white back feet; the tail tip becomes snow white;
- no moss and no mushrooms: instead a small crown of three pale-blue ice crystals on top of its head between the ears, a thick snow-white fur ruff round its neck, and a red knitted scarf tied over the collar with one end hanging at its chest;
- eyes bright blue.
Mouth closed in a small happy smile, no breath puffs.
View: three-quarter front view, straight-on camera height, centred, filling about 85 percent of the image. This image will be turned into a 3D model, so keep everything attached to the body and nothing floating. Plain flat light-grey background, no ground, no shadow, no text, no glow outline around the body. Even soft lighting.
E
gen 06_frost_wilf_glowcap.png 06_frost_wilf_glowcap.txt -i "$GLOWCAP"
ls -la *.png
