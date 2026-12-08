# Story — the bog is rising

Owner, 2026-11-13: "ok now we gotta change the areas to actually progress as a
story." The outline below was put to the owner and approved the same day, with
two picks: the areas stay open while the game is in playtest (the story plays
in order; `Config/Launch.locks` already opens them in order at launch), and
each beat is **Codex stills with motion** (no new music upload).

## The thread

Deep under Bogheart Caverns, Grandmother Gulp has woken up hungry. Every gulp
swells the bog. It already drowned a village, and everything that lived down
low is being pushed uphill. The heroes start at the top and follow the trouble
down to where it starts. Each boss leaves a new WANTED poster for the next one,
as the opening's poster was for King Bloblin.

| # | Area | Boss | Why it is there | Beaten: what it uncovers | Next poster |
|---|---|---|---|---|---|
| 1 | Mossy Glade | King Bloblin | Slimes crawled up out of the wet; the biggest grabbed a crown (the opening cutscene stays as it is) | His chest holds no gold, just bog water and Royal Jelly, and a slime trail into the Thornwood | THE BROODMOTHER |
| 2 | Thornwood | The Broodmother | Spiders don't belong here: she fled the rising water and webbed the wood shut | Her web falls; a road runs downhill to a village under water | OLD TOLLCRAB |
| 3 | Drowned Village | Old Tollcrab | The village went under one night; the crab moved into the sunken church bell, and every toll wakes the drowned | One last clear toll; the water drains into a glowing cave under the church... GULP | GRANDMOTHER GULP |
| 4 | Bogheart Caverns | Grandmother Gulp | The source: a giant toad swelling the bog with every gulp | She spits out the Bogheart Pearl; the bog sinks and the village dries out; then the wind turns | THE TEMPEST ROC (to be continued) |

The two boss items were named by the story: Toll Bronze is the **BELL SHARD**
(a piece of the Tollcrab's bell) and Bog Pearl the **BOGHEART PEARL** (the
heart of the bog, in Gulp's belly). Their keys stay `TollBronze` and
`BogPearl`, because saves hold them.

## How it plays

A **beat** is four stills: what the boss's defeat uncovered, the last the next
WANTED poster with a line on why that boss is there. It plays once, the first
time the boss is beaten (or, for a save that beat it before this, the next
time), when the player leaves Victory: then NEXT, RETRY or LOBBY goes on under
the black at its end. Each still pans and zooms slowly with its words on a
panel under it; a tap (click, A, Return, Space) moves on after 0.8 s, SKIP (or
B, Escape) ends it. About 14 s a beat.

- `Config/StoryBeats` — the words, holds, moves and sounds of each still, the
  uploaded halves.
- `Util/StoryBeatRules` — which beat is owed, where a still sits in its window
  (pure; `tests/StoryBeatRules.spec`).
- `UI/StoryBeat` — draws it; `Client/Main` plays it as Victory is left.
- `Run/RoomController` — the summary's `story`, the area whose beat a win
  owes; `Remotes.StorySeen` and `Wallet.sawStory` write it down
  (`SaveSchema` version 12, `storySeen`).
- Art: `assets/concepts/blocky/ui/story/beats.py` (Codex, from the opening's
  frames, the boss icons and the arena sheets), `assets/ui/story/cut_beats.py`
  (the 16:9 bands kept in `assets/ui/story/beats/`, two halves each uploaded).

## Not done

- Acts 3 to 5 are not built; the Tempest Roc's poster ends the story for now.
- No place outside the beats says the story yet (the portal screen, the Dex).

## Area cutscenes (the next boss, after the last one falls)
Each area after Mossy Glade has a cutscene of its own with its boss, made as
the King's opening was: Codex frames, a Claude Design clip, ported into
`Config/AreaCutscenes/<Area>` and drawn by `Util/StoryMotion` through
`UI/StoryCutscene.playArea`. All five are in (2026-12-08):

| Area | Cutscene | Boss | Frames | Length |
|---|---|---|---|---|
| Thornwood | The Twang | the Broodmother | 23 | 30.9 s |
| Drowned Village | The Bell | Old Tollcrab | 24 | 29.9 s |
| Bogheart Caverns | The Island | Grandmother Gulp | 22 | 28.9 s |
| Windswept Cliffs | The Bridge | the Tempest Roc | 19 | 26.9 s |
| Frostpeak Pass | The Sneeze | Rimeheart | 19 | 26.6 s |

Thornwood's overlays are the engine's own. Each later clip has overlays of its
own (bubbles and a bell's rings, glowcaps and bog water, rain and lightning,
snow and an avalanche): its module ports the Design's functions as
`Look.worldFx` (drawn with a group's camera) and `Look.screenFx` (across the
screen), reading each group's `fx` table and drawing with the engine's `Pen`
(`Config/StoryMotion`). The engine itself gained only what several share: a
camera `sway`, a growing rumble (`rumbleTo`, `ramp`), a `breath` of zoom, a
late kick, timed `flashes`, and a ring in a colour of its own.

**On a tall screen** (the game is locked to portrait, so this is what every
phone shows) each has a camera of its own, since 2026-12-08: the module's
`PORTRAIT` table, laid over its landscape groups by `Util/StoryReframe`. A tall
screen shows a strip of each frame about 405 px wide, so a shot's subject is
centred, a wide shot (the three heroes side by side, a village, a bridge) is
panned across, and the pushes are gentler. Claude Design made a phone version
only of the King's opening; these five were framed by hand from the frames, by
that version's rules, and no pan is faster than its fastest (800 px of screen a
second, which `tests/AreaCutscenes.spec` holds them to). The frames, timings,
sounds and overlays are the landscape ones.

Not done on any of the five: music of its own (each plays its boss's game
sounds on the big moments, over whatever music is playing).

**When one plays** (owner, 2026-12-07: "the new cutscenes that were made should
play right after the defeat clips of the last boss to get the player excited to
fight the next boss"): a win over an area's boss owes the **next** area's
cutscene. As the player leaves Victory, that boss's beat plays, then the
cutscene under the beat's closing black, then what they pressed. A boss beaten
again with the beat already watched plays the cutscene alone. A player who was
past that boss before the cutscene existed sees it the first time they load
into a level of its area, over the loading screen. Once per player either way,
watched or skipped (`cutscenesSeen`, `SaveSchema` version 38).

- `Util/CutsceneRules` — `after` (what a boss win owes), `mayMark` (what a
  client may say it watched), `owed`; pure, `tests/AreaCutscenes.spec`.
- `Run/RoomController` — the summary's `cutscene`; `UI/StoryBeat` plays it and
  fires `Remotes.CutsceneSeen`; `Wallet.sawCutsceneAfterBoss` writes it down
  only when the boss before it is beaten.
- `Run/Party` + `UI/AreaLoading` — the loading-screen fallback.
