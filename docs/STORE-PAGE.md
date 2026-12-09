# Store page pictures

The icon and thumbnails for the experience's store page (owner, 2026-11-27: "Yes, make them"), in
`assets/store/`. Every one is a real Studio Play capture of the game (main 5a47317a for the lobby and class
select, 83460c87 for the rest), not drawn or generated art. The owner picks and uploads them on the Creator Dashboard (Places, the experience,
Configure: Icon and Thumbnails). Claude uploads nothing. `contact-sheet.jpg` shows them all side by
side, with each icon at small sizes too.

## Thumbnails, 1920 x 1080

**Removed 2026-12-08:** the owner picked from numbered sheets of every thumbnail, picked none of these, and said "Final, remove rest". `thumb-1-lobby.png` alone stays, because `game-style/thumbs.py` and `community/community.py` read it as their picture of the lobby. The others are in git: `git show 89c2afbd:assets/store/<file> > <file>`. `contact-sheet.jpg` still shows them beside the icons.

| File | What it shows |
|---|---|
| `thumb-1-lobby.png` | The lobby from above the fountain: the Weapon Shop, the Egg Hatchery and the portal hall. No HUD. |
| `thumb-2-fight.png` | A Thornwood fight (2-5) with upgrade cards in play (Multishot's fan of arrows, Blaze's fire and more) hitting a charging pack, damage numbers, the run HUD and skill bar. |
| `thumb-3-boss.png` | King Bloblin in the Glade Heart (1-10), his slam ring under him, the hero in front, his boss bar on top. |
| `thumb-3b-boss-leap.png` | A second boss pick: King Bloblin in mid-leap against the sky. |
| `thumb-4-egg-hatch.png` | A Mythic hatch: Glimmerhorn bursts out with the pink rays, confetti, NEW! and the MYTHIC banner, over the lobby. |
| `thumb-5-class-select.png` | Choose Your Class: Ranger, Arcanist, Warden and Assassin. |

Five is the set asked for; `thumb-3b` is a spare for the boss slot.

## Icon options, 512 x 512

| File | Pet | Colour |
|---|---|---|
| `icon-a-glimmerhorn.png` | Glimmerhorn, Mossy Glade's Mythic, glowing blossoms and its Mythic ring | moss green |
| `icon-b-slime-prince.png` | Slime Prince, King Bloblin's heir (Legendary), crown and glowing eyes | slime green |
| `icon-c-ember-wilf.png` | Ember Wilf (Legendary) | ember orange |

Pets, not a hero: in this game the hero is each player's own Roblox avatar holding the class
weapon, so an icon of the hero would be the owner's avatar. Each pet is the game's own model,
lit in Studio and cut out exactly from two frames (one on black, one on white), on a round glow in
the pet's own colour with pixel + stars. There are no words on them.

## How they were made (to redo one)

- Studio Play with `Workspace.SkipIntro`; the camera held with the RenderStepped, PreRender, Heartbeat
  and simulation hooks; HUD layers turned off each frame where a picture wanted none; the pointer
  hidden. The window was grabbed with `PrintWindow` (`PW_RENDERFULLCONTENT`), which reads Studio's
  pixels even behind another window and without taking focus.
- Fight: the Sandbox's dummies plus `DebugSpawnEnemy` Thornwood enemies, the cards from `DebugGrant`.
  Boss: `PortalStart(1, 10)`, `DebugRoom(25)`, with tough cards so the hero lives long enough (King
  Bloblin kills a level-1 hero in seconds). Egg: the server's `EggHatched` sent to the client, so the
  real reveal plays (nothing was hatched or granted).
- Roblox keeps its own menu buttons at the viewport's top left in Play. The 3D scenes are cut from
  below them, and the class screen's corner is refilled from its own header.

## Drawn thumbnails, simulator style, 1920 x 1080 (2026-12-08)

**All 25 removed 2026-12-08** with their contact sheet: none was picked ("Final, remove rest"). They are in git at 89c2afbd. `egg-style/thumbs.py` stays, because the game-look script is built on it.

Owner: "i need 25 thumbnails made in the style of steal an egg", then "codex", "in this session". They
are in `assets/store/egg-style/` (`t01-...jpg` to `t25-...jpg`; `contact-sheet.jpg` shows all 25). Unlike
the captures above these are **drawn art, not the game's own frames**: one Codex picture each (rule 9)
in the bright simulator-thumbnail look that game's page uses (one big moment, the hero tagged YOU! with
a red arrow, red "!!", a rainbow name, a plain bright backdrop). Every hero, boss, pet, egg, chest,
enemy and card icon is this game's own, drawn from its sheet (attached to the prompt); nothing of the
other game's was given to Codex or copied. The owner picks and uploads; Roblox shows at most ten
thumbnails on an experience, so 25 is a pool to pick and rotate from. Claude uploads nothing.

| # | Words on it | What it shows |
|---|---|---|
| 01 | KING BLOBLIN, YOU! | King Bloblin chasing the Ranger across a meadow |
| 02 | MYTHIC EGG | The Ranger carrying a giant Mossy Glade egg, Moss Slimes after him |
| 03 | SHHH!, YOU!, ZZZ | The Assassin tiptoeing past the sleeping Broodmother |
| 04 | BLOCK!, YOU! | The Warden's shield stopping Old Tollcrab's claw in the flooded village |
| 05 | DON'T GET EATEN, YOU! | Grandmother Gulp's tongue shooting at the Arcanist |
| 06 | DON'T FALL!, YOU! | The Ranger on a plank bridge over the clouds, the Tempest Roc diving |
| 07 | RIMEHEART, YOU! | Rimeheart roaring over the Warden |
| 08 | MYTHIC!, YOU! | The Aurora Drake bursting from a Frostpeak egg beside the Arcanist |
| 09 | PICK YOUR CLASS! | Ranger, Arcanist, Warden and Assassin in a row |
| 10 | MULTISHOT!, YOU! | The Ranger's fan of arrows into a crowd of Moss Slimes |
| 11 | PICK 1! | Three upgrade cards (Blaze, Deep Freeze, Chain Lightning) over the Ranger |
| 12 | COLLECT PETS! | The Ranger leading Mosslet, Glade Fox, Slime Prince and Glimmerhorn |
| 13 | NOOB, PRO | The Ranger with a small bow and a slime, against the Ranger with a golden bow and Glimmerhorn |
| 14 | LEGENDARY!, YOU! | A golden bow rising from the Mossy Glade chest |
| 15 | SURVIVE!, YOU! | The Ranger ringed by slimes, boars and Spore Puffs |
| 16 | PLAY WITH FRIENDS! | Ranger and Warden back to back under King Bloblin |
| 17 | ENDLESS MODE, YOU! | The Assassin at the foot of a tower of floors |
| 18 | SIX WORLDS! | The Ranger before six portals, one per area |
| 19 | MYTHIC PET! | The Zephyr Whale in the sky over the Ranger holding a Windswept Cliffs egg |
| 20 | GRAB THE LOOT!, YOU!, ZZZ | The Assassin reaching for the Frostpeak chest beside sleeping Rimeheart |
| 21 | DODGE!, YOU! | The Assassin dashing out of a warning circle as a Bramble Boar lands |
| 22 | FREEZE!, YOU! | The Arcanist's frost orb and three Yetis in ice cubes |
| 23 | SLAM!, YOU! | The Warden's slam throwing boars and slimes into the air |
| 24 | WHICH EGG? | The six eggs in a row, the Frostpeak one cracking |
| 25 | BEAT EVERY BOSS!, YOU! | King Bloblin, Old Tollcrab and the Tempest Roc over the Ranger |

**To redo or add one:** `assets/store/egg-style/thumbs.py` holds the shared style prompt (`HEAD`) and
each picture's scene and references (`JOBS`). `python -I assets/store/egg-style/thumbs.py draw 07`
draws what has no picture in `raw/` yet (delete `raw/07-....png` to redraw), `cut` makes the JPGs and
`sheet` the contact sheet. Codex draws 3:2 (1536 x 1024) and fills it to the edges whatever margin it is
asked for, so `cut` flattens each picture by 6% and drops the calmest rows (plain sky or ground) from
the top or the bottom rather than cutting the middle band, which had cut words in half. `raw/` (the
uncut pictures, prompts and logs) is not in git; the hero sheets (`assets/concepts/blocky/players/`)
are not either and are read from the main checkout.

**Not checked:** each picture was looked at on the contact sheet only (384 px wide), where every word
reads right; none was read at full size for a small drawing slip. They are an artist's picture of the
game: a model in them can differ in detail from the one in game.

## Drawn thumbnails, the game's own look, 1920 x 1080 (2026-12-08)

**Ten of these 25 removed 2026-12-08;** what is kept is listed under "the owner's picks" below.

Owner, on the set above: "those are good starts, make it more in the style of my game", "but still eye
catching". The same 25 moments, same numbers and names, redrawn in `assets/store/game-style/`
(`contact-sheet.jpg` shows all 25). The first set stays where it is; the owner picks from either.

What changed from the simulator look:

- **The place is the game's.** Each fight is in its own area's arena, rebuilt from the arena sheet
  (`assets/concepts/blocky/arenas/`): Mossy Glade's checkered grass and mossy block walls, Thornwood's
  thorn hedges at dusk, the Drowned Village's turquoise water and blue-roofed houses, Bogheart's dark
  cave and cyan mushrooms, the Windswept Cliffs' slate platforms and bridge over the clouds, Frostpeak's
  blue ice. Hatching, classes, pets, the six portals and the egg row are on the lobby plaza (from the
  store capture `thumb-1-lobby.png`). The sky is the game's painted blue with big clouds.
- **Voxel, matte.** Cubes with visible steps and flat colours as on the model sheets, not glossy toys.
- **The game's lettering.** Fredoka One capitals in the gold-to-orange of the lobby signs with a navy
  outline; MYTHIC in its hot pink, LEGENDARY in gold. No rainbow words, no YOU! labels, no pointing
  arrows, no "!!". The only words are each picture's headline (the first word or words of its row in
  the table above), plus ZZZ on 03 and 20.
- **The game's effects.** Red warning circles under a boss attack, arrows as streaks with white trails,
  cross sparkles, cube debris, the pixel-stepped rays of the hatch reveal, the navy and cyan card of
  the interface on 11.
- **Still loud:** a low, close camera so the subjects fill the frame, rim light, one moment a picture.

**Nine redone with real upgrades and weapon skins** (owner, same day: "redo some with some of the
upgrades that are in the game and skins"). These nine no longer match the table above; the other
sixteen do. Each upgrade is a card in `Config/Abilities` drawn from its own card picture, each weapon a
skin in `Config/WeaponStats` drawn from its own shop picture (`assets/ui/shop/icons/`), and the cards on
11 are the game's own frames (`assets/ui/glow_toy_cards/cards/`).

| # | Words on it | What it shows | Was |
|---|---|---|---|
| 10 | PHOENIX ARROW! | The Ranger's Mythic upgrade burning through boars and lurkers in Thornwood | Multishot (drawn as a fan, which Multishot is not) |
| 11 | LEVEL UP!, MULTISHOT, PHOENIX ARROW, ARROW STORM | The Ranger reaching up to three cards with the game's Multishot, Phoenix Arrow and Arrow Storm icons (two Legendaries round a Mythic). **The first of four tries, the owner's pick, with one card swapped** (below) | three made-up cards, PICK 1! |
| 13 | NOOB, PRO | Twig Bow against the Neon Circuit set's Livewire Bow, with Glimmerhorn | a made-up golden bow |
| 14 | LEGENDARY! | The glade's Legendary Ember Fang Bow rising from the Mossy Glade chest | a made-up golden bow |
| 15 | THOUSAND CUTS! | The Assassin's Mythic upgrade: a shadow striking each of eight Yetis and Snow Sprites | Survive |
| 17 | ENDLESS MODE | The Warden raising the Nebula Blade (Endless room 100's Mythic) as toads and Glowcaps pour in | a tower of floors, which the game does not have |
| 20 | WEAPON SKINS! | The four classes by the weapon shop: the Ranger drawing the Mythic Skyrender Bow, the Arcanist with the Mainframe Staff, the Warden with the Mythic Nebula Blade, the Assassin with the Glitch Daggers. **The first of three, the owner's pick, with two holds redrawn** (below) | the Rimeheart chest nap (the same joke as 03) |
| 22 | BLACK HOLE! | The Arcanist's Mythic upgrade dragging Harpies and Cliff Goats in on the cliffs | Freeze |
| 23 | EARTHBREAKER! | The Warden's Mythic upgrade cracking the Drowned Village's path under zombies and Shellbacks | Slam |

**11 and 20 went round four times; what stands is the owner's pick.** In order:

1. Drawn (PR #795). 11's first try had badge-shaped cards with the three icons copied faithfully. Claude
   redrew it to get the frames' tall shape before showing it, and that second try came back with the
   Multishot icon's bow facing away from its arrows. 20 was WEAPON SKINS!, the classes with the Neon
   Circuit set. Owner: "the bow on the upgrade thumbnail is backwards, also the skins thumbnail looks
   weird. include mythic skins and make it look not so ai".
2. Both laid out from the game's art with PIL, no heroes (PR #796). Owner: "i liked the style of the
   pictures before with the player models just execute them better".
3. A drawn Ranger with the real cards set on top, and 20 drawn again with Mythics (PR #797). Owner:
   "no make them how they were before, the first card thumbnail was good".
4. **So 11 is the first try again, as it was drawn** (its bow is right: string on the left, arrows
   flying right, as the game's icon). **20 is the drawn MYTHIC SKINS!** of round 3: the same picture as
   WEAPON SKINS! with Mythic weapons, drawn from each weapon's large front view
   (`.../weapons/skins/`), each also described in words, with the side of the bow its string is on
   spelled out. On it the Northern Light's orb came out as an eight-sided gem ring round the star where
   the model has a round pearl.

5. Owner, on the first try put back: "use a different card besides dual bows, use another legendary".
   The right card became the Legendary **Arrow Storm** in the gold frame by a Codex **edit** of the
   picture, not a redraw: the first try attached first, the game's Arrow Storm icon second, and the
   prompt naming the one card to change and everything to keep (the prompt is kept beside the uncut
   picture in `raw/edit/`). Checked against the first try: same hero, cards, lettering and backdrop,
   the picture a touch larger in its frame; the Multishot bow still right; the new icon matches the
   game's.

6. Owner, asked which skins picture to keep: "First one back and that upgrade card one looks good".
   **20 is WEAPON SKINS! again**, the first drawn one, the file itself taken back from PR #795. The
   drawn MYTHIC SKINS! is gone from the set (its uncut picture is kept in `raw/`). Both 11 and 20 are
   now the owner's own picks.
7. Owner, on the restored skins picture: "no make it better". **One Codex edit of that same picture**,
   fixing only its two awkward holds: the Ranger's bow string ran across his face with no arrow, and
   the Warden's arms were crossed over his sword. He now draws an arrow on the Mythic Skyrender Bow
   and the Warden holds the Mythic Nebula Blade upright, fist on hip. The Arcanist, the Assassin, the
   lobby and the lettering are as they were. The first try is in git (PR #801) and in `raw/first/`.

Lessons for the next one: show the owner the first try before "improving" it; fix the one fault named
and nothing else; keep every earlier picture (`raw/` held this one); a redraw can break what the last
one got right, so look at icons and bows zoomed in each time.

`assets/store/game-style/thumbs.py` holds this set's style prompt and scenes and runs the first set's
drawing and cutting code (same `draw`, `cut`, `sheet` commands). The place reference goes last in each
picture's list.

**A fault to know when redrawing:** asking Codex to keep the top and bottom 12% "plain" made it paint a
separate strip of sky across the top with a visible seam (two of the first three). The prompt now asks
for one continuous picture with the words clear of the edges, and none of the 25 has the strip (checked
by a row-jump scan of the top of every uncut picture, and by eye on the sheet).

**Not checked:** looked at on the contact sheet (384 px wide) and along the top and bottom edges of ten
of them at half size; no picture was read whole at full size. Some headlines sit close to the top edge
(05's outline touches it). Drawn, not captured: the Endless tower on 17 is not a thing in the game, and
a model can differ in detail from the one in game.

## Two more, and the owner's picks (2026-12-08)

The owner was sent numbered sheets of all 72 thumbnails ever made (screenshots 1-6, simulator
style 7-31, the game look 32-56, earlier versions 57-72; the sheets, their key and the script are
in `assets/store/game-style/raw/pick/` on the PC, not in git) and answered with the numbers to
keep "so far", and: "Do one with trails as well and another with secrets".

| # | Headline | What it shows |
|---|---|---|
| 26 | TRAILS! | The Assassin, the Ranger and the Arcanist sprinting across Bogheart Caverns, each with a trail from the trails' own Codex sheets: Mythic Starfall, Royal Goo, Tide Bell |
| 27 | SECRETS! | The Ranger chasing the Golden Bloblin as it bursts into gems in Mossy Glade, the cracked rock and the hidden chest behind, a gold question mark over each |

27 is its first try plus one Codex edit: the first try copied the Moss Slime too closely (gold moss
and mushrooms on its head, no crown, too big), so the edit redrew only the slime as the game's
Golden Bloblin, a little plain gold slime in a crown. The first try is in `raw/first/`.

**Kept** (25, all in `assets/store/game-style/`, shown together on its `contact-sheet.jpg`; the
owner, asked whether the list was final: "Final, remove rest"):

- From the set as it stands: `t02`, `t05`, `t07`, `t08`, `t09`, `t11` (Arrow Storm), `t12`, `t13`,
  `t14`, `t15`, `t16`, `t21`, `t22`, `t24`, `t25`.
- Earlier versions, brought back into the folder from git for it: `t10-multishot-horde`,
  `t13-noob-vs-pro-first`, `t15-surrounded`, `t17-endless-tower`, `t20-rimeheart-chest-nap`,
  `t22-deep-freeze`, `t23-warden-slam`, `t11-level-up-dual-bows`.
- The two new ones, `t26-trails` and `t27-secrets` (owner, shown both: "Keep both").

**Removed** (2026-12-08, all in git at 89c2afbd): the screenshots `thumb-2` to `thumb-5` and `thumb-3b`,
all 25 simulator-style pictures, and from the game look `t01`, `t03`, `t04`, `t06`, `t10` (Phoenix
Arrow), `t17` (Endless Mode), `t18`, `t19`, `t20` (Weapon Skins), `t23` (Earthbreaker). Their
scenes are still in the two `thumbs.py`, and `cut` with no numbers cuts every picture it finds in
`raw/`, so give `cut` its numbers or the removed ones come back.

Roblox shows at most ten, so ten of the 25 go up; the owner picks and uploads them.

## The community's icon and banner (2026-12-08)

For the Roblox community the free chest asks players to join (`docs/ROBUX-STORE.md`, "The FREE
CHEST"). Owner: "create me a thumbnail and banner for the group that fits in the roblox community".
Both are in `assets/store/community/`; the owner uploads them when creating the community. Claude
uploads nothing.

| File | Size | What it shows |
|---|---|---|
| `community-icon.png` | 512 x 512 | The letters AB in the ARROWBORNE logo's own gold brick lettering on its dark stone plate, the logo's green arrow through them, on midnight blue with a cyan glow and + sparkles |
| `community-banner.png` | 1920 x 480 | The ARROWBORNE logo in the middle of the lobby plaza, the Ranger and the Arcanist on its left, the Warden and the Assassin on its right, each with a round glow in its own colour; the look of the game-style thumbnails |

How it got there:

1. First try: both cut straight from the title picture (the logo over the World Tree). Owner:
   "Change them", then picked "Bright drawn style".
2. Both drawn by Codex in the game-style thumbnails' look, the icon as the four heroes over the logo.
   Owner: "the square icon should just be a design and the letters AB like a logo". The banner stayed.
3. The icon drawn as the AB monogram on two backdrops, midnight blue and sky blue. Owner: "Midnight
   blue".

`community.py` holds both prompts, the drawing call and the cuts (`draw`, then `cut`). Codex draws
3:2 whatever it is asked, so the banner is a 4:1 strip of its picture, and the icon's square is
taken wider than the picture is tall (Codex drew the arrow past the middle square) with the plain
backdrop carried on above and below.

**Differs from the game's logo:** on the banner the logo's plate is grey stone and its arrowhead
silver; the title's plate is dark brown and its arrowhead green. The icon's monogram keeps the
brown plate and the green arrowhead.

**Not known:** the size Roblox wants for a community banner, or whether the page takes one. No
official figure was found (unofficial pages say 1100 x 300 and 1200 x 300), so it is 4:1 with the
logo in the middle; recut it from `BANNER_TOP` and the strip's shape if the upload page says
otherwise. Checked whole and at 150 and 48 px (the icon), and the banner's logo close up; not every
hand and weapon at full size.
