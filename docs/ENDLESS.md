# Endless mode

Owner, 2026-10-27: an infinite mode alongside the story, with rewards for passing certain
floors, built before co-op.

**Endless is a stage mode, not a new map.** `Balance.StageConfig.mode` already decides a run's
shape from data — `"Rooms"` walks a list, `"Waves"` holds one arena and sends waves into it.
Endless is a third value, `"Endless"`: the Waves loop with no last wave, a per-floor curve in
place of the stage's fixed `enemyDamage` / `enemyHealth`, and an arena that changes every ten
floors instead of never.

The alternative considered and rejected was a dedicated endless map. Endless is defined by its
curve, not its scenery, and a bespoke map is a lot of art for something the existing arena kits
already do. Rotating the built areas also means every area added later shows up in Endless for
free.

---

## The floor

**A floor is one wave.** A Waves stage is 20 waves at roughly 8–12 minutes
(`docs/PROGRESSION.md`), so a floor is about 30 seconds and the depths read as:

| Floor | Time in |
|---|---|
| 10 | ~5 min |
| 20 | ~10 min |
| 30 | ~15 min |
| 50 | ~25 min |
| 100 | ~50 min |

A floor-50 run is well past the story loop's 8–12 minutes. That is the point of the mode, and
it is also why every tenth floor is a place to leave: a player who wants ten minutes takes
floor 20 and banks.

### Floor kinds

Floor kind and the card draft are **orthogonal**, so there is no precedence table to get wrong:

- **Boss** — `floor % 10 == 0`
- **Mini-boss** — `floor % 5 == 0` and not a boss floor
- **Fight** — everything else

and separately, on clearing any floor where `floor % 3 == 0`, the player drafts. Floor 15 is a
mini-boss fight *and* a draft; floor 30 is a boss fight *and* a draft. A draft is never
displaced by a fight and never has to be deferred.

This replaces `Balance.Waves`'s `valkyrieAt` / `angelAt` / `bossAt` positions for this mode —
Endless gets its own `Balance.Endless` schedule block rather than bending the story one.

### The checkpoint beat

After every boss floor, a beat with no fight in it. The player picks one of three: a full heal,
an extra card, or the Endless shop. This is the Archero 2 shape and it is also where the mode's
one real decision lives — see **Bank or push** below.

---

## The curve

Compounding from floor 1, on top of the area's own values:

```
enemyHealth = 1.045 ^ (floor - 1)
enemyDamage = 1.030 ^ (floor - 1)
```

Since 2026-10-31 both start below the area's own (health ×0.7, damage ×0.7) and health climbs at
1.0872 (`Balance.Endless`). Damage starts at ×0.5 since the owner's playtest of 2026-11-19 ("i got
2 shot" in the teens): floors 11–20 are Thornwood's volley shooters, met in Mossy Glade gear.

**Health grows faster than damage on purpose.** Spongy enemies are a worse run; enemies that
delete you without warning are a worse *game*. The player should always see the wall coming.

### Why not ×1.08–1.12

That rate was floated before the build curve was checked against it, and it is too steep. With
a draft every 3 floors and cards deliberately modest (~+10% effective each after the 20% cut in
PR #342), run power reaches about 2.6× by floor 30 and 4.6× by floor 50. Against ×1.10 per
floor, enemy health is 10.8× by floor 25 — the wall lands around floor 22–28, not 40–60.

At ×1.045, health is 9.0× by floor 50 against the player's 4.6×, and account power (pets,
weapons, gear) covers the rest. That puts the wall near floor 45–55 for a geared account and
deeper as the account grows, which is the hook: **your best floor is a readout of your
collection.**

These two numbers are the whole difficulty of the mode. They go in `Balance.Endless` and get
retuned from measured runs, not from feel.

### Count

Enemy count grows with the floor off the area's base, **capped** — the arena only fits so many
and the device tiers have projectile budgets (`docs/PERFORMANCE.md`). Reach the cap around
floor 30 and let the multipliers carry it from there.

### Hard floor cap

Stop at floor 200. Nothing should overflow, and the leaderboard should be bounded.

---

## Area rotation

Floors take the arena and roster of a built area, ten floors each, then loop:

| Floors | Area |
|---|---|
| 1–10 | Mossy Glade |
| 11–20 | Thornwood |
| 21–30 | Drowned Village |
| 31+ | loop, with a modifier per lap |

Each lap past the first adds one modifier — enemies fire faster, a second elite joins every
mini-boss, a floor hazard — so loop two is not loop one with bigger numbers. Modifiers are a
list in `Balance.Endless`, drawn in order so a run is reproducible.

Bosses on boss floors are the areas' own bosses, which is already how `StageConfig.finale`
works.

**How many of them is the area's own ramp** (`Balance.EndlessArea.bossByLap`, owner 2026-10-28:
"for level 30 and 50 and on every time he appears in endless it should be 2 king bloblins"):
a list by lap, its last entry carrying on for every deeper lap. Mossy Glade's `{ 1, 2 }` is one
King Bloblin at floor 10 and **two** at 30, 50, 70 and deeper; Thornwood has none, so the
Broodmother is always alone. By lap and not by floor, so "the second time this area comes
round" still means that when a third area joins the rotation and a lap stops being twenty
floors. Nothing else ever changes a boss floor's count — not the depth ramp, not the count
bonus — because a second king is not a harder fight, it is a different one.

Two bosses get **one boss bar each**, stacked, under one title reading "SLIME KING ×2"
(`UI/BossBar`): a single combined bar would have to show the pair's total health, and then its
thirds would mark nothing, since the pair crossing two thirds of their combined health is not
when either king summons his slimes.

---

## Rewards

Two layers, because they do different jobs. Milestones get a player up the first climb;
repeatable currency keeps the mode worth replaying once the milestones are claimed.

### Milestones — one-time, per account

| Floor | Reward |
|---|---|
| 10 | 5 pet eggs |
| 20 | 5 weapon crates |
| 30 | 5 eggs and 5 crates |
| 50 | 5 eggs, one guaranteed Legendary or better |
| 75 | 5 crates, one guaranteed Legendary |
| 100 | **any one Voidglass weapon, the player's pick** (the Nebula Blade, a Mythic, or the Orbit Bow, Starwell Staff or Comet Daggers, Legendaries), 10 eggs and 10 crates, a Mythic in each |
| 150 | **any one Lantern Bloom weapon** (the Petalfall Blade among them), 10 eggs and 10 crates, a Mythic in each |
| 175 | **any one Starwish weapon** (the Wishcutter Blade among them), 10 eggs and 10 crates, a Mythic in each |

**Rooms 150 and 175** (2026-12-04, the skin-unlock list; owner: "do all of that"): the season
pass's two blades stay within reach for good. The Petalfall Blade was the premium track's alone (a
Mythic behind Robux) and the Wishcutter Blade December's alone, so a Warden had no lasting way to
either; the pass still gives them first and far sooner.

**Room 100's pick** (owner, 2026-11-19: "make sure that the player has a choice BETWEEN THE MYTHICS
AND LEGENDARIES FOR ALL CLASSES for the endless rewards and the battlepass", "the space and sakura
ones"): the milestone owes a pick of the Voidglass set (`Balance.Endless.milestones` `pick`,
`Util/RewardPickRules`), saved (`rewardPicks`, save v29) and taken on the lobby's pick panel
(`UI/RewardPick`) once the run is over: four tiles, one for each class. The client sends only the
weapon (`Remotes.RewardPick`); the server gives it only if it is of an owed set and can be taken
(`Wallet.pickReward`). The Nebula Blade is held once; a bow, staff or daggers already held comes as
another copy to merge.

**Built 2026-11-11, at the owner's word** ("MAKE IT MORE LIKE 5 EGGS AND 5 CRATES. ROBLOX GAMES HAVE
THAT EXTREME REWARD. I WANT IT TO FEEL NECESSARY TO BEAT THESE ROOMS"): each is hatched and opened for
the player the moment its floor is cleared, free, the furthest egg and the furthest stocked crate
for their class that they have reached (by the launch's gates, whichever way the launch switch is:
`Util/PrizeRules`, 2026-11-16), on top of its Soulstones (`Server/Data/EndlessPrizes`). The cosmetic and the title the
first table had at 30 and 100 do not exist, so those floors pay in eggs and crates too.

Soulstones themselves now buy eggs and crates at the Soulstone shop on the Endless portal's screen
(`Config/SoulstoneShop`). Since 2026-12-02 (owner: "the soulstones shop should also have a weapon
skin line", then every themed set, always) the shop has three tabs, EGGS, CRATES and SKINS: SKINS
sells every stocked themed set's weapon for the class played, in any week, one each as the
Blacksmith sells them, at `setPrice` (1,500, a placeholder: about ten good runs).

### The reward set — designed, not built

Owner, 2026-10-28, with reference sheets: the Endless rewards are a matched **astral set**, two
pieces so far. Both are drawn and **nothing is modelled yet** — notes only until the owner says
to build them.

- **Astral Arc**, a bow — `assets/concepts/blocky/weapons/endless/astral_arc_views.png`.
  Front, side, back and three-quarter, a close-up of the centre star and its orbit ring, and
  four views of the star-tipped arrow that goes with it.
  When it is built it is given once and so takes `earned = true` in `Config/WeaponStats`: no
  merge tier, no MERGE, never in a crate (owner, 2026-11-14, `ShopRules.merges`).
- **Orbit Manta**, a pet — `assets/concepts/blocky/pets/endless/orbit_manta_views.png`.
  Front, right, three-quarter, back and top, plus exploded wing layers, the ring on its own,
  and how the ring sits around the body.

They share one design language so they read as a set: black body, lavender panels, silver trim,
a hot pink four-point star and a faceted low-poly cut. Both carry a **silver orbit ring** — on
the bow around the centre star, on the pet floating around the upper body, encircling it
without intersecting. The bow sheet's material swatches are black, lavender, silver and pink.

Three things are still open:

- **Which floors they sit on.** The table above puts pet eggs at 10 and 50 and gear at 20 and
  75, and a pet and a bow fit that shape, but the owner has not said which goes where.
- **Their rarity.** Every Legendary and Mythic has to glow, and a Mythic's glow is a rainbow
  (the owner's standing rule). These sheets show a pink glow, not a rainbow, so the tier has to
  be settled before either is modelled.
- **Whether the set grows.** Two pieces cover two milestones; the table has six.

When they are built they go through the usual pipelines — the weapon pipeline for the Arc and
its arrow, the pet modelling route for the Manta — and must match these sheets 1:1 in game.

### Repeatable — at checkpoints, not per floor

Pay the currency **at each boss floor**, not per floor. Payment lands exactly where the
bank-or-push decision is, and a per-floor dribble makes the decision quieter.

Growing per block, with a per-run cap at roughly the floor-60 total. Past that, depth pays
prestige — leaderboard, milestones — and not currency. **Without the cap, Endless is a gold
firehose** the moment one account's build outruns the curve.

The currency is **Soulstones** (owner, 2026-10-27), its own, spent in an Endless-only shop, so it
never inflates the story economy (`Config/Economy` coins and gems). Stored as the version 6 save's
`soulstones`, drawn as SOULSTONES (`SaveSchema.SOULSTONES`), and paid only through `Data/Wallet`.

### Bank or push

Rewards **vest at each boss floor** and are written to the profile there, not at the end of the
run. Then:

- **Die** — keep everything vested; lose the current block's progress.
- **Leave at a checkpoint** — keep everything, including the block just cleared.

Lose it all on death and nobody pushes. Lose nothing and there is no tension. Vesting every ten
floors is the middle, and writing at the checkpoint means a disconnect costs the run but never
the rewards.

**No mid-run resume in v1.** The run is lost on disconnect; the rewards are not. Resume is a
later feature if the logs say people are dropping deep runs.

---

## Saving

`SaveSchema` version 6 (and its migration test — CLAUDE.md non-negotiable 7, never a schema
change without one):

- `endlessBest: number` — deepest floor reached, 0 until the first run
- `endlessMilestones: { [string]: boolean }` — milestones claimed, keyed by floor
- the Endless currency, alongside `coins` and `gems`

Server-owned, like every other payout (`Data/Wallet`). The client is told what floor it is on
and never reports one — floor is what the leaderboard and the milestones pay on, so a client
that could claim a floor could claim a Mythic.

---

## Where it is entered

Its own lobby portal, in the row with the areas, **unlocked by beating 1-10**. Endless with no
cards learned and no gear is a death at floor 6; clearing the first area's boss is the proof
that the mode is worth opening.

### The Endless guide (2026-12-07)

Owner: "make sure that there is a tutorial telling the player what endless is after they beat
area 1. showing them how to get there, how the mode works, and about the shop as well."

The next time a player stands in the lobby with King Bloblin beaten, a card comes up, once ever:
ENDLESS IS OPEN!, three pages with NEXT and then LET'S GO!.

| Page | Says |
|---|---|
| THE RIFT GATE | the gate glows east of the fountain; follow the gold path and press PLAY |
| HOW IT WORKS | floors never end and get harder; a card every 3 floors; a boss every 10, then a gift and push deeper, or BANK & LEAVE |
| SOULSTONES | every boss floor pays them and they are kept on a fall; spent on eggs, crates and gear sets in the SOUL SHOP on the gate's screen |

When it closes a gold arrow bobs over the gate with ENDLESS under it and gold tiles run from the
player toward it, until they come within 16 studs, leave the lobby, or two minutes pass.

- `Config/EndlessGuide`: the pages and the path's numbers. `{draft}` and `{boss}` in a page are
  filled from `Balance.Endless`, so the card cannot disagree with the mode.
- `Util/EndlessGuideRules`: who is owed it, the pages as read, when the path goes (pure,
  `tests/EndlessGuide.spec`).
- It is a first-time tip (`Config/Tips` key `EndlessGuide`), so the save's `tipsSeen` shows it
  once and no schema changed. `UI/FirstTips` asks for it before anything else the profile says is
  new, waits for the lobby to be free (no story beat, cutscene, loading screen, reveal or open
  station), and opens `UI/EndlessGuide` in place of a tip plate; `Fx/EndlessPointer` draws the path.
- A player who had beaten the King before this shipped sees it on their next lobby visit.
  Studio's `UnlockAll` profile counts it as read.

## Leaderboard

A board on `endlessBest`, following `Run/StoryLeaderboard`'s pattern and
`docs/LEADERBOARD.md`: HIGHEST ENDLESS FLOOR REACHED, one of the lobby's two boards
(its heading is on it since 2026-12-06; it was DEEPEST DELVERS in the docs
and nameless in the game). A player's best is also raised to their save's
`endlessBest` as they join, so a lost write mends itself.

**And a weekly tournament** (2026-11-18): each player's best floor this week
(Monday 00:00 UTC reset), the faster run breaking a tie, with prizes for the
top 1, 10 and 100 and a band for every floor reached, paid on the next join
(`Run/WeeklyTournament`, `docs/LEADERBOARD.md`). Its board, THIS WEEK'S
DELVERS, is gone from the lobby since 2026-12-06 (two boards only); the
tournament runs and pays as before.

---

## Co-op

Endless is co-op's second mode, not its first. Everything co-op needs from Endless is in
`docs/COOP.md`; the two decisions Endless itself has to answer are there too — credit for a
floor, and what happens when a player leaves mid-run.
