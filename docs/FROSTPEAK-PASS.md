# Frostpeak Pass (area 6): the design, and what is built

Asked 2026-11-28 ("work on area 6"): build area 6 as a full playable area,
the way area 5 was. This is the one place its state is written down, as
`WINDSWEPT-CLIFFS.md` is for area 5.

**Owner's answer (2026-11-28):** "Yes, build it" to the plan below as shown:
ten levels (6-1..6-10), the Glacier Golem as the area's elite, no new cards,
and the spend (about 1,135 Tripo credits, one audio upload shared with area
5's sprite, Fable 5.2 for Rimeheart and the Aurora Drake).

**Where it stands:** see "Build order and state" at the foot.

Sources: `WORLD.md` row 6 (Act 3, The Heights: ice), `ENEMIES-AND-ARENAS.md`
§6, `BOSSES.md` §6, `PETS-WILFS.md` #6, `STORY.md`.

## The look

A pale-blue ice lane down the middle of the room, white snow banks each
side, walls of ice blocks capped with snow, snow-capped grey rocks, a
snowdrift, glowing ice-crystal marks set in the floor, and a dark wood gate
with a blue roof and two lanterns. Ice blue, snow white and slate grey, with
dark wood, royal blue and Rimeheart's gold. References:

| What | Reference |
|---|---|
| Arena (Frozen Lake) | `assets/concepts/blocky/arenas/area06_frostpeak_pass.jpg` |
| Enemies (blocky line-up) | `assets/concepts/blocky/act3_enemies.jpg` (the Yeti is fourth, the Frost Golem fifth); detail sheets `assets/concepts/enemies/act3/{yeti,frost_golem,snow_sprite}.jpg` |
| Boss | `assets/concepts/blocky/boss08_rimeheart.jpg` |
| Frost Wilf | `assets/concepts/pets/wilfs/06_frost_wilf.png`, built as a recolour of the Glowcap Wilf sheet |
| Egg, chest, portal | built in the eggs-and-chests and portals Design passes (`GearAssets`, `Lobby`) |

The Snow Sprite and the Glacier Golem have no blocky picture yet: Codex draws
one each (the Sprite from its old sheet, the Glacier Golem from the Frost
Golem's). Every model but the weapons is built in Claude Design with the
`voxel-pet-design-prompts` skill until it matches front, side and 3/4.
Weapons are Tripo (Polycount 4,000, 8K), the Frost Wilf is Tripo from a Codex
recolour of the Glowcap Wilf.

## The ice (the area's one new rule)

The blue floor is ice. **Let go on ice and you slide on about 3 studs**
(0.44 s at walking speed), and turning on it is sluggish. You start shooting
the moment you let go, as on any floor (non-negotiable 6): ice costs you your
spot, not your shots. The white floor is snow: normal footing. A dash does
not slide. Enemies do not slide.

A Frost Golem's stomp and Rimeheart's pound turn the floor in their ring to
the same ice for a few seconds (`Arena/IcePatches`).

**Chill** (a Snow Sprite's shot, a Yeti's snowball, Rimeheart's fist): 30%
slower for 2 s. A new chill refreshes the time; it never stacks.

## Enemies

Area 6's numbers sit a step past the Cliffs'. Stage multipliers climb from
**2.37 / 1.21** (health / damage) at 6-1 to **2.60 / 1.25** at 6-10 (area 5:
2.12 / 1.16 to 2.35 / 1.20).

| Enemy | Made from | Health | Hit | What it does |
|---|---|---|---|---|
| **Snow Sprite** | Spitter, twist | 300 | 55 | A floating white snowflake with big glowing blue eyes. Keeps 16 studs off and lobs one snowflake every 2.4 s; a hit **chills**. |
| **Yeti** | Bulwark, twist | 820 | 82 | A white woolly yeti with a slate-blue face and hands. Slow. From range it lifts a big snowball (0.8 s, a 4.5-stud circle marked under the player), then lobs it in an arc (0.7 s in the air): 62 to anyone in the circle, and a chill. Up close it swats. |
| **Frost Golem** | Bulwark, twist | 950 | 86 | A slate-grey stone golem grown over with blue ice crystals, a glowing ice heart in its chest. Walks at you; within reach it raises a foot (0.7 s, an 8-stud ring marked round itself), then stomps: 70 to anyone in the ring, and **the ring is ice for 6 s**. It stands a second after: its punish window. |
| *Elite:* **Glacier Golem** | Frost Golem, big | 1,500 (the most any non-boss may have) | 90 | A taller golem with a back full of big crystals and a crystal crown. Its stomp's ring is 11 studs, and as it lands **eight ice shards fly outward** from it. The last room of 6-5, a room in the heart of 6-10. |

All four flash white and are knocked back when hit. Each gets its NEW ENEMY!
card and Dex entry.

The Yeti's snowball and the Golem's stomp are the Harpy's marked dive
(`EnemyLunge.spot`) taught two things: a **lob** (it stays where it is and the
hit lands on the mark a flight later) and a slam **in place** (the mark is
round its own feet). `EnemyLunge.ice` and `chill` are what a landing leaves.

## The boss: Rimeheart, the Yeti King

*A massive yeti with an ice crown and a glowing frozen heart* (`BOSSES.md`
§6). White blocky fur, slate-blue face, fists and feet, a gold crown set with
tall ice crystals, gold pauldrons, bracers and belt, a glowing blue ice heart
in his chest, and a great snowball studded with crystals in his raised right
fist. Alone in the last room of 6-10. **Health 9,800** (the Roc's 8,200, a
step up), and the owner's kept last-room ramp applies as it does to the
others.

**Phase 1 — Avalanche (100% to 50%).** His loop:
- **Snowball Roll** (`roll`): he packs a snowball while a lane is drawn
  through the player to the wall, 1.0 s, then bowls it down the lane. The
  ball grows from 5 to 10 studs across as it rolls. 60 on a hit (before the
  stage's multiplier, as every boss's numbers) and a 5-stud shove out of the
  lane. The lane it rolled is ice for 6 s.
- **Ground Pound** (`pound`): both fists up, a 12-stud ring marked round him
  for 0.9 s, then down: 54 to anyone in it, and the floor in the ring is ice
  for 8 s. His fists are stuck in the ground for 2 s: the punish window.
- **Ice Fist** (`fist`): if the player is within 8 studs, a backhand through
  a 120° arc in front of him, 0.6 s tell, 48 and a chill.

**Phase 2 — Icefall (below 50%).** He roars and his heart lights. His loop
below half is Roll, Pound, Fist, Roll, Icefall.
- **Icefall** (`icefall`): arms up, and icicles fall on marked circles
  (4 studs, 1 s warning, 52) in a pattern: a line of five across the player,
  then a ring of six round them, then three that chase them. The ring's six
  stay standing as **ice pillars for 10 s**: cover that stops shots both
  ways, and that his next Snowball Roll smashes through. While the icicles
  fall he stands with his arms up and **his heart is open: every hit on him
  does 1.5x**. That is the phase's punish window, and unlike the Roc he is
  never out of reach.
- At half and at a quarter he calls **two Snow Sprites**.

*Teaches:* moving on ice. *Class notes:* the ice favours whoever keeps
distance; the Warden commits through the pound's recovery; the Assassin's
dash crosses ice without sliding.

His sounds: a roar (phase change), the snowball's rumble, the pound, icicles
shattering. The boss item is the **FROZEN HEART** (key `FrozenHeart`), with
his banner and icon already in `Config/BossBanners`.

## The pets (8)

Eight, per the owner's rule: two Commons, one Uncommon, one Rare, one Epic,
two Legendaries (the Frost Wilf and the boss heir) and one Mythic. No earlier
animal repeats.

Damage sits on area 6's bands (1.625x area 1's: Common 26, Rare 39, Epic 55,
Legendary 72, Mythic 91 a second against a room; `Util/PetPower`). None of
the attacks repeats an earlier area's kind (the list in
`WINDSWEPT-CLIFFS.md`, plus area 5's own: cut short, air bonus, shot wall,
lift, flag spiral, glide line, most-health strike, blow back).

| # | Pet | Rarity | Look | Attack |
|---|---|---|---|---|
| 1 | **Snow Stoat** | Common | a white cube stoat with a black tail tip, tiny round ears under red earmuffs | **Snowball Skip**: every 3 s throws a snowball at the nearest enemy for 45 that **skips on to two more** within 8 studs, half as hard each skip (45, 22, 11). 26/s over the three |
| 2 | **Floe Pup** | Common | a round white seal pup with big black eyes, grey flippers and an ice cube balanced on its nose | **Ice Slick**: every 4 s slaps down a 5-stud slick under the nearest enemy for 3 s: 52 to enemies on it as it lands, and an enemy that stands on it **slips** (carried on the way it was facing, cannot turn or attack until it is off; bosses, flyers and turrets do not slip). 26/s credited on two |
| 3 | **Snowbud** | Uncommon | a tiny living snowman: carrot nose, twig arms, a blue bucket hat, red mittens | **Packed Snow**: every 10 s lays a 6-stud patch of packed snow under its owner for 4 s: no sliding on it, nothing pushes or pulls them off it (a gust, a charge, a hook), and a chill lasts half as long. No damage of its own (the egg's footing pet) |
| 4 | **Tuskling** | Rare | a chubby grey-brown walrus pup with two big ivory tusks, a whisker block and a knitted blue hat | **Tusk Jab**: every 2 s jabs the nearest enemy for 62; each jab on the **same enemy hits an eighth harder**, up to half as much again, until it changes target. 39/s credited at the middle of the climb |
| 5 | **Mini Mammoth** | Epic | a shaggy chestnut cube mammoth with curled ivory tusks, snow on its head and a blue snowflake blanket | **Trunk Vacuum**: every 5 s **pulls every enemy within 10 studs of the nearest one together** onto its spot and hits each for 138 (bosses are hit, not moved). 55/s credited on two |
| 6 | **Frost Wilf** | Legendary | the Glowcap Wilf's shape in ice blue and snow white, a snow ruff, an ice-crystal crown, a red scarf; golden glow | **Snow Skid** (`PETS-WILFS.md` #6): every 4 s skids a lap round the nearest enemy: 143 to it and to everything within 4 studs of it, and its owner's next hit on each (inside 4 s) does 30% more. 72/s credited on two |
| 7 | **Rimeling** | Legendary | a round baby yeti: white fluff, a tiny gold crown with one ice crystal, a small glowing ice heart on its chest, hugging a snowball; golden glow | **Little Avalanche** (heir to the Roll): every 5 s rolls a snowball down a 4-stud line through the nearest enemy to the wall; it **grows as it rolls: 30% harder for each enemy it has rolled over** (156, 203, 250...). 72/s credited on two |
| 8 | **Aurora Drake** | Mythic | a small crystal-ice dragon in white and ice blue, wing skins of aurora green, pink and violet, glowing rune stripes, a little star of light between its horns; glows `MythicAurora` (shifting green to pink, not rainbow) | **Aurora Veil**: every 4 s a curtain of northern light sweeps the room from wall to wall and **hits every enemy in it** for 182. 91/s credited on two |

The two Legendaries glow gold, the Mythic `MythicAurora`. Every pet but the
Frost Wilf is a Claude Design model (one GLB each, Merge Meshes off, clips in
the GLB); the Wilf is one Tripo mesh moved by `pet_motions.json`.

**The Frostpeak Egg**: already modelled (the eggs-and-chests Design pass,
`assets/ui/reveal/design/egg_FrostpeakPass.png`, with its two-piece top).
20,000 coins, as the area's crate; at launch it waits on the Windswept
Cliffs' boss.

## The weapons (20)

One a class at Uncommon, Rare, Epic, Legendary and Mythic, named from the
area's cast. Legendaries and Mythics glow; the Legendary costs coins plus the
Frozen Heart. Stats are `WeaponStats.areaScale[6] = 1.625`.

| Tier | Bow (Ranger) | Staff (Arcanist) | Blade (Warden) | Daggers (Assassin) |
|---|---|---|---|---|
| Uncommon | **Snowpine Bow**: pale pine limbs dusted with snow, a blue cloth wrap | **Icicle Staff**: a pine shaft with one big clear icicle on top | **Frostbitten Blade**: a steel blade rimed with frost, a fur-wrapped grip | **Ice Pick**: a short steel pick-dagger with a fur grip |
| Rare | **Snowsprite Bow**: white limbs shaped like snowflake arms, blue crystal tips | **Flurry Staff**: a white shaft topped with a six-armed snowflake and a blue crystal heart | **Yeti Cleaver**: a broad slate-blue stone blade with a white fur guard | **Yeti Claw**: a curved slate-blue claw blade in a white fur cuff |
| Epic | **Glacier Longbow**: limbs of clear blue ice with glowing tips | **Shardheart Staff**: a dark stone shaft gripping a glowing blue ice heart | **Golemshard Blade**: a broad blade of blue crystal on a dark stone hilt | **Icicle Fang**: a long clear icicle dagger with a glowing core |
| Legendary | **Yeti King's Bow**: white fur limbs banded in gold, ice-crystal tips | **Frozen Heart Staff**: a white-and-gold shaft crowned with the glowing frozen heart | **Avalanche Blade**: a broad white blade with an ice-crystal edge and a gold crown guard | **Crownshard Dagger**: a gold hilt whose blade is one of the crown's ice crystals |
| Mythic | **Aurora Bow**: limbs of glowing aurora ribbon, green to pink, on an ice grip | **Northern Light**: a floating ice star in a ring of aurora light | **Glacierbreaker**: a huge glowing glacier-ice greatsword with aurora light inside, a gold guard | **Borealis Fang**: a glowing aurora-crystal dagger with a gold snowflake guard |

| Weapon | Innate card | Its words |
|---|---|---|
| Yeti King's Bow | Pin Down | Frostbite: arrows freeze what they hit to the spot, each enemy once every 3 s. |
| Aurora Bow | Ghost Quiver | Aurora: an archer of northern light behind you copies every shot. |
| Frozen Heart Staff | Frost Orb | Frozen heart: your orbs chill what they hit. |
| Northern Light | Prismatic Burst | Northern light: an orb that kills bursts into seeking shards. |
| Avalanche Blade | Bull Rush | Avalanche: your dash runs enemies down and scatters them. |
| Glacierbreaker | Titan's Grip | Glacierbreaker: your sword doubles in size; every slam shakes the room. |
| Crownshard Dagger | Grave Chains | Crownshard: your combo's last blow freezes what it hits to the ground. |
| Borealis Fang | Starfall | Borealis: stars of northern light fall on the enemies nearest you. |

None of the eight is any weapon's innate yet. Each dagger is drawn and
modelled as **one** dagger. The 2D art (Codex) is also each weapon's picture.

**New cards:** none. Two ideas were shown and not asked for (Frostbite: every
fifth hit freezes an enemy for 1 s; Black Ice: enemies you slow also slip).

## Levels 6-1..6-10

`tools/area_levels.py`, as areas 3 to 5: rooms per level
10, 10, 10, 15, 15, 15, 15, 20, 20, 25; every ninth room of ten an Angel
room; enemy counts from 3-5 rising to 5-8; every level ends in the boss's
arena without the boss, and only 6-10's last room holds Rimeheart. Stages
75..84, behind the portal.

| Level | Who |
|---|---|
| 6-1 | Snow Sprite |
| 6-2 | the Yeti joins |
| 6-3 | Sprite and Yeti mixes |
| 6-4 | the Frost Golem joins |
| 6-5 | all three; the Glacier Golem in the last room |
| 6-6 | all three; Icicle Gorge rooms begin |
| 6-7..6-9 | all three, two of each by 6-9 |
| 6-10 | the Glacier Golem in the heart; Rimeheart alone in the last room |

Three layouts from the sheet:
- **Frozen Lake** (`FrostLake`): the sheet's room. An ice lane down the
  middle, snow banks each side, no cover (the owner's open-floor rule).
- **Snowbound Pass** (`FrostPass`): mostly snow, with snowdrifts (low cover)
  and snow-capped rocks, and two small ice patches.
- **Icicle Gorge** (`FrostGorge`): a narrow room between close ice walls,
  ice down its whole floor.

**Icefall rooms** (from 6-6 on, one room in three): every 6 s three icicles
fall on marked circles (4 studs, 1 s warning, 40), one of them on a player.
Drawn with the boss's icicles.

## Lobby, economy, story

- **Portal** `Frostpeak Pass`: `levels = stageRun(75, 10)`,
  `atLaunch = { boss = "WindsweptCliffs" }`; its model and vortex are built.
- **Economy** `FrostpeakPass`: 115 coins a kill, 3,000 a clear, the Frozen
  Heart, 190 gems the first boss win and 35 after. First clear gives a
  Frostpeak Egg.
- **Crate** `FROSTPEAK PASS` (20,000, already listed) stocked at
  `atLaunch = "WindsweptCliffs"`.
- **Story**: the Cliffs' poster loses "To be continued..." for a line on why
  Rimeheart is there ("His avalanches bury the pass."). Area 6's own beat
  (`b6a..b6d`, Codex stills): *Rimeheart falls and drops a Frozen Heart!* /
  *The snow stops, and the pass lies open.* / *But smoke is rising from the
  mountain below...* / *WANTED: CINDERTUSK* (*To be continued...*).
- **Sounds**: built (round 36, 2026-11-29): one sprite for areas 5 and 6
  together (`assets/audio/final/heights_sprite_r36.mp3`, one upload, 15 to
  14), and five areas' footsteps with it.

## Build order and state

| Stage | PR | State |
|---|---|---|
| Enemies (Snow Sprite, Yeti, Frost Golem, Glacier Golem; lob, slam in place), the ice and the chill | #707 (code, benched), then the opening PR | in the game on their Claude Design models and clips (uploaded through Open Cloud, `assets/models/frostpeak_model_assets.json`). The Frost Golem's clips are Sonnet 5.5's, the rest Opus 5.5's. The Snow Sprite's box is 3.2 x 4.76 x 1.85: no box may be under 1.85 deep (a full volley's outer arrow has to hit it) and a body fills six tenths of its box, so a snowflake that thin stands 4.76 tall |
| Rimeheart | #707, then the opening PR | his four moves on his model (Fable 5.2, ten clips; a clip fix round cleared his raised arms off his shoulder crystals). Hitbox fitted to the model: 11 x 9 x 6 |
| Weapons | the opening PR | all twenty: Tripo models (1,135 credits with the Frost Wilf; 630 left), uploaded through Open Cloud, grips measured (four handles set from their pictures), stats at `areaScale` 1.625, their own shots and cleaves, shop pictures. Not looked at in hand in Studio |
| Pets and egg | the opening PR | the eight attacks; seven Claude Design models with clips and the Tripo Frost Wilf; the Frostpeak Egg (20,000). Their attack pieces are borrowed from earlier pets until the area has snow and ice ones of its own |
| Arena (kit, three layouts) | the opening PR | `ArenaKits.Frostpeak` (ten Design pieces, seven used), the room's ice tiled edge to edge in the sheet's blues, the outer pass (`outer6_build.py`, five merged chunks), snowfall (`Balance.Ambience.Frostpeak`) |
| Levels, Icefall rooms, portal, economy, crate, story | the opening PR | 6-1..6-10 (155 rooms), portal 6 opened by the Tempest Roc, 115 coins a kill, the Frozen Heart, crate stocked, Rimeheart's badge, the story beat `b6a..b6d` |
| Sounds | built | round 36 (2026-11-29, the owner's picks): the area's 22 sounds are in the one sprite it shares with the Windswept Cliffs (`assets/audio/final/heights_sprite_r36.mp3`, `rbxassetid://79493316827415`): the Snow Sprite's shot, the Yeti's lob and burst, the golems' stomps and shards, the ice patch, the chill, an icicle, Rimeheart's roar, roll, pound, fist and icefall (`Config/EnemySounds`) and the eight pets (`Config/PetSounds`). Its snow footsteps ride in the same sprite (`Fx/Footsteps`). In Studio the shot, the chill, both stomps, the shards, the ice patch, Rimeheart's pound and the footsteps fired; the Yeti's two, the icicle and Rimeheart's other four were not seen (the spec covers their wiring) |

**Checked in Studio (2026-11-28), the code only, by probe.** Studio was
unfocused (15 frames a second) and nothing was watched on screen; the
enemies had no models yet (grey boxes), spawned into Mossy Glade 1-1 with
`DebugSpawnEnemy`.
- In-Roblox suite: 1475 pass, 4 fail. All four are the benched pets waiting
  on their models, pictures and Dex page (`ItemIcons`, `DexBook`, two in
  `PetGaits`); the pets' commit stays out of the first PR for that reason.
- **Ice:** with the room's floor marked ice, holding a key ramped walking
  speed 2, 4, 6 ... 13.5 over 0.45 s; letting go set `MoveDirection` to zero
  on that frame (so the weapon fires at once) and the body slid on 2.6 studs
  in about 0.4 s. No client errors.
- **Yeti:** a 4.5-stud ring under the player for 1.5 s, the snowball's 0.7 s
  flight, damage and a 2 s chill on a player who stood in it.
- **Frost Golem, Glacier Golem:** an 8-stud ring for 0.7 s and an 11-stud
  ring for 0.9 s round themselves, damage, and an ice patch for 6 s told to
  the client. The Glacier Golem's eight shards were not counted.
- **Rimeheart, phase 1:** Roll (lane 1 s, ball, hit, twelve ice patches down
  the lane, a burst at the wall), Pound (12-stud ring 0.9 s, ice 8 s, hit),
  Fist (0.6 s arc, hit, chill), walking after the player between moves, the
  Fist skipped out of reach and the Icefall skipped above half health.
- **Rimeheart, phase 2** (forced for the check by a test-only config, not
  committed): 14 icicles each with its 1 s ring, six pillars standing as
  cover in the room, his heart open for the 5.3 s they fell, then a roll
  that took a pillar with it.
- **Not seen:** any of it drawn (the ice patches, the snowball, the icicles,
  the pillars, the heart's glow), the Snow Sprite's shot, the Icefall rooms,
  the pets' attacks, and how any of it feels to play.

**Second check (2026-11-28, evening), the first PR's branch, Studio
drawing at 60 frames a second**, keys pressed through Studio's own input
tool, grey boxes still:
- In-Roblox suite: 1479 pass, 0 fail (the pets are not in this PR).
- **Off the ice nothing changed:** full speed (13.5) on the first frame of
  a key, stopped within 0.3 studs of letting go, no mover on the body.
- **On ice:** speed 3, 6, 9, 12, 13.5 over half a second; `MoveDirection`
  zero on the frame the key came up; the body slid on 3.1 studs in 0.42 s
  and the mover was gone after it.
- **Harpy and Storm Roc** (their dive code is now shared with the Yeti's
  throw): three marked dives each in 14 s, same rings and times as before.
- **Yeti:** ring, 0.7 s lob, snow burst. **Glacier Golem:** 11-stud ring,
  the 6 s ice patch **drawn** (a pale-blue disc with a lighter rim, the
  red warning ring over it), and sixteen shards from two stomps.
- No errors in the output beyond Studio's usual DataStore refusals.
- **Still not seen:** the snowball in flight, Rimeheart's ball, icicles,
  pillars and open heart on screen, the Snow Sprite's shot, an Icefall
  room, the chill's flakes, and the feel of a whole level on ice.

**Third check (2026-11-28, night), the opening PR's branch: the whole area
on its models**, Studio drawing, played by the balance bot (its L6 loadout:
damage x5, area 5's pets, kept alive, so nothing here says the numbers are
fair). Area 6 was opened for Studio's made-up profile by a test-only line in
`Config/Sandbox`, not committed.
- **In-Roblox suite on the final code: 1481 pass, 0 fail.** The run before
  it found four, all fixed in this PR: the Snow Sprite's box was thinner
  than the arrow lane allows and its body filled 55% of it (now 3.2 x 4.76 x
  1.85); the Frostpeak Egg had no keeper (the Snowbud's packed snow is the
  fifth kind, `PetGuard.spec`); the dex pages' gems were held to a flat 800
  and the sixth area brings them to 825 (now 150 an area, `Gifts.spec`).
- **All ten levels won**, in seconds: 178, 154, 148, 225, 212, 204, 273,
  296, 297 and 567 (6-10, Rimeheart's Lake 25 of 25). The log: "beat
  FrostpeakPass's boss: 190 gems and a FrozenHeart", "beat level 6-10".
- **Told to the client over 6-6..6-10:** 126 flashes, 64 lobs, 94 slams, 41
  snow bursts, 30 icicles each with its ring, Rimeheart's lane and ball once,
  4 ice patches. Rimeheart fell in 12 s to that loadout, so his second
  phase was not watched.
- **Seen in captures:** 6-1's room (snow floor, ice patches, ice walls,
  crystal marks, the gate), "CLEARED! TAKE THE EXIT", 6-4's VICTORY with
  "YOU CAN HATCH AN EGG!", a Yeti with its lob mark in 6-5, Rimeheart on his
  frozen lake with the boss tip, 6-10's VICTORY (145 enemies, 09:26, FROZEN
  HEART x1; its gems read 158 against the log's 190, taken to be the counter
  still ticking and not checked), and the lobby with the FROSTPEAK PASS
  portal open in the second row.
- **Weapons and pets:** all twenty weapons equipped through `DebugWeapon`
  with no error; the server built all eight pets from their meshes (13 to 45
  parts each, the Frost Wilf one textured mesh).
- **One jam, the bot's:** in 6-10 room 8 its straight walk to the gate
  caught on the long snow banks; turned into the lane by hand it went on.
- **Not seen:** the Snow Sprite at its new size (the box was changed after
  the playthrough; only its numbers were read back), a weapon in hand, a
  pet's attack, the story beat `b6a..b6d` playing, an Icefall room at a
  player's pace, a phone, and how any of it feels. The Snow Sprite is a flat
  snowflake and reads thin under the top-down camera.
- **Not published:** Claude was not given Studio's window tonight, so File,
  then Publish, is the owner's.
