# Progression design

Arrowborne is **Archero's combat inside a Pet Simulator / Steal an Egg progression shell.**

Two loops, deliberately different in shape:

| | Run loop | Meta loop |
|---|---|---|
| Model | Archero | Pet Simulator, Steal an Egg |
| Length | 8–12 minutes | weeks |
| Power | drafted, **lost on death** | collected, **permanent** |
| Feel | tense, skill-expressive | number-go-up, always climbing |
| Where | inside an area | in the lobby |

The run loop provides the skill and the tension. The meta loop provides the reason to log in
tomorrow. Neither works alone: Archero's own meta is thin, and Pet Sim's own activity is a
click. Putting real combat under a real collection game is the whole pitch.

---

## The lobby

A persistent hub. Players see each other, their pets trail behind them, and the progression UI
lives here. It is the first thing a new player sees, so it carries the art direction.

Contents:

- **Area portals in a row**, left to right, in unlock order. Cleared ones are open and lit.
  The next one is visibly locked with its requirement shown. Everything past that is fogged
  but *visible* — you can always see how far the game goes.
- **Egg stands**, one tier per unlocked area
- **Pet inventory / equip**, **gear**, **upgrades**
- **Rebirth plinth** (late; see below)

Seeing the locked content is the point. Pet Sim's whole engine is a visible wall with a price
on it.

---

## Area gating

**Clear an area to permanently unlock the next.** Clearing means killing the area's final boss
once. That unlock is forever and survives death, rejoin and server restart.

Each area is a complete themed package:

| | |
|---|---|
| Stages | ~20, boss every 10 (see `RESEARCH-archero.md` §2) |
| Enemies | its own roster, built from the five archetypes with new art and stats |
| Theme | its own palette and environment kit |
| Currency tier | its own coin type, worth roughly 10× the previous area's |
| Egg tier | its own egg at the lobby stand, with its own pet pool |

Replaying a cleared area is always allowed and is how you farm that tier's currency. Players
will grind area N to afford the pets that make area N+1 survivable — that back-and-forth
between the two loops is the engine.

### Gate on clearing, not on currency

Pet Sim gates zones behind a coin price. We gate on **beating the boss**. This matters: it
keeps the run loop load-bearing instead of decorative, and it means no player can buy past
content they cannot play. Currency still gates *power* (pets, gear, upgrades) — just not
*access*.

---

## Pets

Pets are the collection hook and they do double duty, which is the neatest part of the merge:
**Archero already has pets as a combat ability** (Wingman, Summon Bat). So a pet is both a
Pet-Sim-style permanent multiplier *and* a visible combat companion that shoots.

- Hatched from eggs with per-tier pools and rarity weights
- Rarities: Common → Uncommon → Rare → Epic → Legendary → Mythic, with Golden and Rainbow
  variants on top
- Each grants a **permanent damage multiplier** plus one combat behaviour (shoots, heals,
  collects gold, tanks a hit)
- Equip a limited number, say 3, so collection creates a real loadout decision
- Duplicates fuse upward, which is what makes a bad hatch still feel like progress

**Every hatch must produce something.** A dupe that fuses is a reward. A hatch that gives
nothing is the fastest way to lose a Pet Sim player.

---

## Currencies

- **Coins**, tiered per area, exponential. Area N coins ≈ 10× area N−1.
- **Gems**, premium, from bosses, first clears and Robux. Spent on hatch multipliers and
  inventory slots.
- No energy. No run gate. See `RESEARCH-archero.md` §6.

Exponential scaling is the Pet Sim feel and it is intentional, but it fights Archero's tighter
combat tuning. **The rule: numbers scale exponentially, difficulty scales linearly.** Players
should feel themselves outgrow old areas. That feeling *is* the product.

---

## Rebirth

Late addition, planned for but not early. Reset area unlocks and coins, keep pets, gain a
permanent global multiplier. It is the standard Pet Sim long-tail and the thing that keeps
month-two players. Design the save schema so rebirth can be added without a migration
nightmare — that is the only thing that matters about it right now.

---

## What this changes architecturally

**1. Persistence moves early and becomes critical.**
Area unlocks, pets, coins and gear must survive from the first playable area. DataStore with
session locking, schema versioning and migration is no longer a late phase — it lands with the
lobby. A wipe in a collection game is fatal in a way it is not in a pure roguelike.

**2. Server authority on currency is now the top exploit risk.**
Collection games are exploit magnets, far more than roguelikes. Coin grants, hatch results,
fusion and area unlocks are server-side only. The client never reports a coin total, a hatch
outcome or a clear. Hatch RNG is rolled on the server, always.

**3. The lobby is a real place with real cost.**
Persistent hub, other players, pets replicating per player, NPC shops, portal state per player.
Budget for it. Pet replication with several players each trailing three pets is a genuine
network and render load — it needs a cap and a cull.

**4. Two balance surfaces that fight each other.**
Permanent multipliers inflate while drafted abilities stay fixed. Without care, late-game
players one-shot everything and the run loop stops mattering. Area enemy stats must scale off
*expected player power at that area*, not off flat values.

## Class levels: the level-up card (2026-12-06)

Owner: "every time that the player levels up they need a reward and
notification that they leveled up". Every class level already gave something
(`Config/ClassLevels`: a gift from 2 to 9, the golden weapon at 10, +3% attack
and health each) and the end screen's plate said LEVEL UP!, small. Now a card
comes up over the screen for it (`ClassLevelPlate.levelUp`, shown by
`UI/LevelUpNotice`): LEVEL UP!, the class's badge with the new level, what it
added, and what it gave as pictures and numbers. One card for a run that
reached several levels. It closes on a press or after 6 seconds; the free
crate's or egg's reveal and the golden weapon's card follow it.

A run left for the lobby (MENU, BACK TO LOBBY) still pays its XP, and used to
level the class without a word, its free crate or egg opened unseen. The
server now sends that gain (`Remotes.ClassLevelUp`) and the lobby shows the
same card and reveals. On a party's run server the trip back to the lobby can
cut it short; what was given is kept either way.

The level inside a run is another thing (`Config/Progression`): its LEVEL UP!
is the card draft, which is its reward.

## A skin unlocked anywhere sounds opened (2026-12-06)

Owner: "anytime a skin is unlocked even if it's not a chest or egg, it should
still play the sound as if it was opened". A weapon plays its chest's sounds
and a pet its egg's: the opening sound, then `new_item` where the burst would
be (`Config/Reveal` `soundBurst`), with `reveal_rare` or `mythic_reveal` on top
for an Epic and up. `Util/UnlockSounds` is the pure half (which sounds, when;
which keys are new between two profiles) and `Fx/UnlockSound` the client half:
it watches `Remotes.ProfileChanged` and plays once for a profile that gains a
weapon or pet with no reveal on screen. It stays quiet when a crate or egg
reveal is running or about to (`Reveal.busy`, `VictoryChests.busy`, and the
items a `RunSummary` or a `ClassLevelUp` gain names, which their own reveals
show), and for the first seconds after joining. The golden weapon card of
class level 10 calls it itself. No new audio: every sound was already in
`Config/Sounds`. `tests/UnlockSounds.spec` pins the pure half.

## A free retry at the boss (2026-12-06)

Owner: "All of them", to five ways to make the game more fun; the first was a
retry at the boss. Losing to a boss sent the party back to room 1 of the level
(fifteen rooms for an area's last), which `docs/PLAYTEST-KID.md` names as a place
a player closes the game.

Once a level, a fall in a room that holds a boss is taken back (`Util/BossRetry`):
DEFEAT's button says RETRY BOSS and its line "ONE FREE RETRY. YOUR CARDS ARE
KEPT" (`Config/EndScreenTheme`, `Util/EndScreenRules`). Pressing it starts that
room over, the boss whole again, with everyone's level and cards kept and full
health behind the revive's shield (`RoomController.requestRestart` ->
`retryBoss`, `RunSession.freeRevive`). In co-op the whole party comes back. The
next fall there is an ordinary defeat: TRY AGAIN from room 1. It covers story
levels, hard mode and the Daily Run; not the tutorial (which cannot be lost) and
not Endless (its boss floors have their checkpoint).

The Robux revive is not offered on a defeat the free retry covers, since it does
the same thing; it is offered as before on the second fall, and stays unspent.
Class XP for the rooms cleared is paid at the first defeat as always, and the
win after a retry pays only what came after it. `tests/BossRetry.spec` holds the
rule and the screen's words.

## Quicker pacing: skip, exit run, one card a room (2026-12-06)

Owner: "All of them", to five ways to make the game more fun. Three of them cut
waiting:

- **The opening can be skipped.** A tap, a click, a key or a pad button during
  DYL.DEVS PRESENTS jumps to the title (`IntroTimeline.skipTo`,
  `UI/IntroCutscene`); the music is moved to the same second, so its hit still
  lands on the picture. A tap while the black screen is still loading is kept
  for when it starts. Small faint words at the foot say so (`Intro.skipHint`,
  TAP TO SKIP on a touch screen). The tap that skips cannot press BEGIN
  ADVENTURE: the button is not up for another 0.8 s.
- **The run to an open gate is 2x the walk**, was 1.5x
  (`Balance.Player.exitRush`). A dash is still the faster thing
  (`tests/Dash.spec`).
- **At most one NEW ENEMY! card comes up in a room** (`Util/EnemyCards`). A
  second new kind in the same room gets the NEW! name tag as the card closes;
  its card stays owed and comes up in the next room, wave or floor that kind
  stands in. Every card is still seen once ever (`enemyCards`); the dex and its
  gems are paid at the first meeting either way.

## A mini boss in the middle of every area (2026-12-06)

Owner: "All of them", to five ways to make the game more fun; this is
"something new in the middle of each area". The kid playtest guessed players
drift away around 1-3 and 1-4 from sameness. Areas 5 and 6 already had an elite
of their own halfway (the Storm Roc at 5-5, the Glacier Golem at 6-5); areas 1
to 4 had nothing.

The last room of each area's middle level is led by a mini boss
(`Config/MiniBosses`, `Util/MiniBossRules`, `tests/MiniBoss.spec`):

| Level | Mini boss | Health |
|---|---|---|
| 1-3 | **Mossmaul** (its own model, 2026-12-08; in a Brood Slime's place) | 2400 |
| 2-3 | **Thornhusk** (its own model; in a Bramble Boar's place) | 2240 |
| 3-4 | **Rowback** (its own model; in a Drowned Zombie's place) | 2040 |
| 4-5 | **Gloomwing** (its own model; in a Shellback's place) | 2700 |
| 5-5 | Storm Roc (its own elite, unchanged) | |
| 6-5 | Glacier Golem (its own elite, unchanged) | |

A giant is the first of its kind in that room's fight, grown: 1.6x the body,
the health above (about a third of the area's boss), 1.2x damage, 0.9x speed,
4x XP. It is the enemy's own model at a bigger size, so no new art: an imported
body is fitted to the bigger box, a hand-built one is scaled by
`EnemyConfig.bodyScale` (`EnemyModel.designFor`, whose cache is now by kind and
box; by name alone the giant got the small body). A gold MINI BOSS plate stands
over it (`Fx/EnemyHealthBars`), the HUD names the room "Mini-Boss", and a
"MINI BOSS!" toast comes as the room opens (not for the two areas' own elites,
whose NEW ENEMY! card is their announcement).

It is an ordinary enemy otherwise: knocked back, flashing on a hit, no `boss`,
so the boss's free retry does not cover a fall to it. Hard mode has it too.
Its numbers are first guesses: nobody has played a whole level into one yet.

### Models of their own (2026-12-08)

Owner, 2026-12-07, asked whether the four giants should stay: "Own models".
All four are in (docs/design-prompts/mini-bosses-2026-12.md has the prompts
and how each was built); Thornwood's Thornhusk came a PR after the others,
when its clips had finished building.

A level's `as` in `Config/MiniBosses` names a `Balance.Benched` archetype, and
that archetype stands in the giant's slot as it is, not grown
(`MiniBossRules.grown`). Each has the health, damage and XP of the giant it
replaced, a NEW ENEMY! card of its own (`miniBoss = true` in
`Config/NewEnemies`: shown once, left out of the dex's four an area), and
borrowed sounds (`Config/EnemySounds`).

| Mini boss | How it fights | Clips |
|---|---|---|
| Mossmaul | walks up and slams the ground where it stands: a ring 8 studs wide, 1.5 s of warning | `Slam` is started so its paws land as the ring goes off (`EnemyDesigns.Imported.strike`, 1.05 s into the clip) |
| Thornhusk | strides up, lifts both arms and brings them down where it stands: a ring 10 studs wide, 1.6 s of warning | `Slam`, its arms landing 0.3 s in, after the 1.1 s `Attack wind-up` lifts them |
| Rowback | snaps up close (0.6 s) and charges from afar (1 s), like the boars | `Charge` while it travels |
| Gloomwing | the caverns' only flyer: swoops to a marked ring (1 s) and throws a fan of seven slow spores from where it lands (its own shot look, `Gloom`) | `Flap` while it swoops (`Imported.dive`) |

Two things the models needed. Rowback was drawn facing along X, so its design
has `turn = -90`. Gloomwing was drawn upright and a stud deep, which the
camera (68 degrees down) showed as a line: its GLB is leaned back 55 degrees
under a new root node (`tools/glb_tilt.py`) before the merge and upload, so
its parts and clips lean together. A lean in the game alone would be undone by
the first clip, because clips are fitted to a model by a turn about Y only
(`Util/ModelClip.fit`).

Checked in Studio (2026-12-08): each stands in its level's last room under the
MINI BOSS plate with its body, lit eyes and all its clips; Mossmaul's and
Thornhusk's `Slam` end with their rings. Not judged by a person: how hard each is, and whether the
borrowed sounds fit.
