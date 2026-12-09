# Fixes

A running log of bugs that actually shipped, newest first.

Entries are written to be found by **symptom**, because that is what you have
when one recurs — usually a sentence from a playtest, not a stack trace. Each
one names what the player saw, what was actually wrong, what was done, and the
measurement that showed it worked. A fix without a number in it is a claim.

Two things make this worth keeping. The same classes of bug recur here:
projectile hit detection has broken three separate times, enemy steering
twice. And **every single one of these was green on all four CI gates** —
Selene, StyLua, `rojo build` and `luau-lsp` — because they were geometry or
state, which no type and no lint can see. If a symptom below shows up again,
start from the cause recorded here rather than from the code.

---

## In the Windswept Cliffs, green patches clipped along the room's edges on a phone (2026-12-08)

**Seen** by the owner on a real phone after the fix below went live (v1390): "its the green patches
on the edges of the arena", and "take that off".

**What they were.** Mostly the walls' own grass: the kit's rim wall and corner pillar
(`assets/models/arenas/windswept_kit/`, from Claude Design: "stacked slate blocks ... with grass tufts
on top") each carried bright green caps, so every one of the 42 wall blocks and 4 pillars round a
room wore a patch of green along its top (seen in Studio's phone view of 5-1 at quality 1). Two more
kinds of grass met the walls. Outside them, the plateau's own cliff
(`assets/models/arenas/outer5_build.py`, `cliff_skirt`) capped 70% of its blocks with a green slab
0.3 studs thick just under the floor's edge, and hung green strips over the lip: a jagged green band
right round the room, under the rim walls (in the builder's own preview it drew as a ring of green
triangles round the floor). Inside them, three grass tufts a wall (`ArenaKits.Windswept.plants`)
lay on the floor within 2.4 studs of it. Not measured on a phone: the owner named the piece, and it
was taken off.

**Fix.** The grass primitives are stripped out of the two pieces' GLBs (11 from the rim wall, 4
from the pillar; everything else in the files byte for byte) and the kit re-bundled with `--srgb`,
as it was first made (the old bundle rebuilds byte for byte from the old pieces); the upload gave the
two pieces new mesh ids and every other piece its old one. Both stand 0.1 kit units lower (1.1 and
1.7), their caps gone. The cliff's blocks are bare slate to the lip (the builder still draws the same random
numbers, so every other piece of the outer arena builds byte for byte as before: 39 of the 46 cliff
blocks changed, nothing else). The rebuilt GLB and the outer chunks went up through Open Cloud;
only `WindsweptPlain_1` and `_2` took new mesh ids (the glow and cloud chunks came back with the ids
they had). The tufts are out of the kit's wall plants (the flag posts and wind streaks stay). After
it, 5-1 in Studio's phone view at quality 1 shows the walls bare slate all round (a before and after
capture), and the outer chunks' nearest green is a spire's grass top 3.2 studs past the wall, where
it was 0 before. Still green inside the room: the boulders' foot grass and a few specks on the path
tiles.

---

## Phones drew every mesh as a rougher, shifted copy; and in the Windswept Cliffs clouds and wind blew through the spires, the path's tiles lay over each other (2026-12-07)

**Seen** by the owner on a real phone, in every room of area 5: "there is still major clipping on the
arena and outer arena". Asked what it looks like, all three: pieces stuck in each other, pieces sliding
through each other as they walk, and flicker.

**Phones drew a rougher copy of every mesh (the whole game, not only area 5).** Every mesh was made
`RenderFidelity.Automatic` (`Server/Util/MeshTemplates`, the one loader behind every arena, kit, enemy,
pet, weapon, lobby and effect model). At the top graphics quality (21, a desktop) Automatic draws the
mesh as uploaded. Below it, which is every phone, the engine draws its own reduced copy: seen in Studio's
phone view of 5-1 at quality 1, 6 and 12, the voxel slabs of the floor tiles, the bridge's planks and
ropes and the spires' blocks sit shifted against each other and poke into their neighbours, differently
at each level; at 21 they are clean. That is "stuck in each other" on a phone, most likely the sliding
too (the copy is picked by distance), and why a desktop never showed it. Proved with two copies of one tile side by side, one made
Automatic and one Precise: only the Automatic one changes with the quality level. **Fix:** the loader
and the bolt template (`Fx/ProjectileRenderer`) make every mesh `RenderFidelity.Precise`, which draws
the uploaded mesh at every quality and distance; `tools/check.sh` ("mesh detail") fails the build on an
Automatic or Performance in `src`. After it, 5-1 at quality 1 and 21 show the same tiles, bridge and
blocks (grabbed at both), and 247 of the 248 meshes in the room are Precise (the other is the player's
own avatar head). Cost, read from the engine's own counters in that room: about 100,000 to 107,000
triangles after against about 93,500 before (the two readings had different enemies on screen), 71 to
102 draw calls. The in-Roblox suite passes with it (1,686 of 1,686).

Two things that mislead here. Setting `RenderFidelity` on a mesh that already exists changes nothing in
Play, and neither does forcing `MeshPartDetailLevel`: only a mesh *made* Precise draws clean. That is why
the 2026-12-05 entry below ("drawn at Automatic and Precise fidelity ... looked the same") ruled this
cause out wrongly. And the editor's quality level is not the phone's: check at `settings().Rendering
.QualityLevel` 1 to 12 in the phone simulator.

**Not changed:** 973 meshes saved in the place itself under `ServerStorage` are still Automatic
(`HatcheryPetIcons` 928, `WeaponChestIcons` 25, `CommonChestEmblems` 11, and eight old import leftovers).
They are the pictures' sources, not what a room draws, and they live in the place, not in this repo.

**The moving sky went through the scenery.** `Fx/SkyDrift` (the outer arena's second pass, 2026-12-05)
sent eight block clouds straight across the sky at the cloud sea's height and wind streaks across the
strips past the walls, neither looking at what stood in the way. Measured against the outer arena's own
blocks (`windswept_cliffs_outer_arena_roblox.glb`, 4,286 of them): 367 of 400 cloud crossings passed
through the slate of a spire, a floating rock, the next plateau or the room's own cliff; a cloud was
inside slate 33% of the time and inside the cloud sea's banks 43% of it, so of eight clouds two or three
were always in something; and 740 of 2,000 streak runs (37%) went through a spire, a flag line or a
floating rock. **Fix:** `Shared/Util/SkyLanes` reads the scenery's pieces (`Config/WindsweptForest`) and
the room as boxes. A cloud now lives in one stretch of clear air (at least `driftRun` 16 studs for its
centre, `driftGap` 1 stud to spare all round), fades in over `driftFade` 4 studs at the upwind end and
out before the downwind one, then takes a fresh stretch; they drift at -3.4 to -3.3, where a cloud's
underside clears the banks' tops (-5) and its heap stays under the room's floor (they were at -9 to
-4.5). A streak starts only where its whole run is clear. 92% of depths across the sky still have a
stretch to drift along, 40 studs long on average.

**The path's slate tiles overlapped at one height.** A path stone is its kit piece at 0.9 of its size:
3.645 studs for the Cliffs' floor tile, at a spacing of 3.6, each turned up to a quarter radian. Every
tile lay over the next (61 pairs across the six rooms' layouts), two faces in one plane, which is what
flickers; and in the bridge rooms one tile lay in the gap the bridge stands in, inside its deck.
**Fix:** `KitLayout.stoneFit` makes a stone no bigger than fits short of the next at its furthest turn
(0.1 studs to spare), the Cliffs' tiles lie square to the room as the sheet's do (`ArenaKits`
`pathTurn = 0`; 3.5 studs now), and the stones stop at a bridge. No other kit's stones change size or
place (every kit room compared before and after).

**Looked for and not found:** flush faces inside the outer arena's model and the ten kit pieces
(`clipping-tools/zfight.py`: none but the wind streak's own two layers, 0.02 studs apart in game, and
the floor tile's moss, the same); kit pieces inside the outer arena's blocks (none in any of the six
rooms).

**Held by** `tests/SkyLanes.spec` (every stretch a cloud is given, and every streak start that passes,
checked against every piece along its whole length; the clouds over the sea and under the floor; enough
clear air left) and `tests/KitLayout.spec` ("no path stone lies over the next or under a bridge", every
kit room).

**In Studio Play (phone simulator, 5-1, this branch):** a recorder ran for 30 s: 25,155 samples of a
drifting cloud's blocks and 4,576 of a wind streak, none inside a piece of scenery or the room; the
clouds stayed between -4.79 and -0.71. The room's path was 10 tiles of 3.5 by 3.5 studs, 3.6 apart, none
under the bridge.

**Left alone:** the outer arena's own mesh has a few blocks set a little into each other as it was built
(a wind curl 0.18 studs into a spire, the cliff 0.39 into a spire's foot); changing them means a new
upload. A wind streak lies up to 0.26 studs under a wall block and a grass tuft up to 0.10 into one.
What still moves against the room as you walk is depth, not clipping: the camera travels 16 studs along
a room, so a spire top 19 studs down slides about 3.7 studs across the view.

**Not seen:** a real phone. Everything above is Studio's phone simulator on a desktop's graphics card.

---

## Co-op: a teammate had no name over their head on a phone, and nothing under them to tell them from you (2026-12-06)

**Seen** by the owner playing with a friend: "there needs to be the name of your teammate ingame and
a circle under their player model as well".

**The name was there and cut off.** Every player wears a name tag in the game's font (`UI/NameTags`),
and it stopped showing 100 studs from the camera (`RANGE`). A touch screen's camera sits 110 studs
from its focus (`Balance.Camera.touch`; an upright phone's sat at 107 before that), so on a phone a
name was drawn only while the player stood at the near end of the room and went out as they walked
up it. A computer's camera sits about 70 away and always showed it. **Fix:** a tag shows from 400
studs (`TeamMarks.NAME_RANGE`), and `tests/TeamMarks.spec` holds that to every screen's camera,
computer, console, phone and tablet, a phone's pulled-back prompt framing included.

**The circle was only yours.** `Fx/CombatMarkers` drew the blue ring under the local player alone.
Each teammate in a co-op run (`Coop.partySize() > 1`) now wears one in gold, laid a step under yours
so the two never fight where you stand together; the off-screen teammate arrow takes its gold from
the same place (`TeamMarks.rings.mate`). Green was tried first and was lost on Mossy Glade's grass.

**Measured (Studio, the phone simulator, an iPhone 13 held upright, 388 x 762):** the camera was 99.7
studs from the player's head where a run starts and 104.7 mid-room, so the old range cut the name
there. With the fix the tag reads `MaxDistance` 400 and the name is on screen mid-room at 104.9
studs. With `TeamMarksSolo` (Studio only) the ring under the character is the teammate's gold,
clear on the grass. In-Roblox suite 1629 of 1629; `tests/TeamMarks.spec` is 5 of them.

**Not played:** a second player. Studio's Play has one, so the ring was seen under the stand-in and
the path that rings another player was read and typed, not seen. On the tracker for the owner and a
friend.

---

## Four boards in the lobby, the two all-time ones with no name on them; FARTHEST ADVENTURERS put players in the wrong place (2026-12-06)

**Seen:** the owner: "i need you to also fix the leaderboards. There should be farthest adventurer,
and highest endless room reached. only 2 leaderboards". In the lobby stood four stone boards in a
row. Two had a heading (THIS WEEK'S DELVERS, TODAY'S RUNNERS); the story board and the Endless
board had none, so nothing said which was which. From where a player arrives, the outer two were
off the screen and the inner two ran off its edges.

**Cause:** four things.

1. *Too many.* The weekly tournament (2026-11-18) and the Daily Run (2026-12-05) each added a
   board beside the first two.
2. *No name.* `StoryLeaderboard.attach` and `EndlessLeaderboard.attach` drew ten rows and the YOU
   row and nothing else. The docs said the title "is the frame's", but `Run/Lobby`'s `buildBoard`
   never wrote one. The two later boards drew their own heading, which is why only they had one.
3. *Wrong places on the story board.* A story score is rooms counted along `Balance.campaign`, and
   the store's name carries that meaning (`docs/LEADERBOARD.md`, "Versioning"). The campaign was
   reshaped on 2026-11-13 and again in PR #759 (2026-12-05: 44 levels of ten and fifteen rooms,
   where `FarthestStory_v2` had been counted along ten Mossy Glade levels of up to 25 waves), and
   the name stayed `_v2`. A stored 175, which had meant "all of Mossy Glade", read as Drowned
   Village 3-7. And `StoryLeaderboard.record` counts a level's rooms only for a player whose best
   has reached that level's first room, so a player whose old score fell short of their real
   level could clear rooms for ever without the board moving.
4. *Off the screen.* The inner pair stood at plan (15.4, 40) so that four fitted. Through the
   lobby's first camera (12 studs behind the spawn, a 40 degree lens) a board there runs 38
   degrees out to the side; a 16:9 screen shows 33.

**Done:**

- Two boards (`Config/Lobby.leaderboard`, `.endlessLeaderboard`; `Run/Lobby` builds two and
  `Main` attaches two). The weekly tournament and the Daily Run are untouched as features: they
  score, write `EndlessWeekly_v1` and `DailyRun_v1`, and pay as before. Their `attach` functions
  stay, unused; with no board attached they no longer spend a `GetSortedAsync` a minute each on a
  top nobody sees.
- Each board has its name across the top: FARTHEST ADVENTURERS (the layout sheet's) and HIGHEST
  ENDLESS FLOOR (`Config/Leaderboard.heading`, `.endlessHeading`, `BoardYou.heading`). **Reworded
  the same day** at the owner's word ("Use my wording", then "use floor"): FARTHEST ADVENTURER and
  HIGHEST ENDLESS FLOOR REACHED. The rows still read `FLOOR 12`.
- The story board is `FarthestStory_v3`; `_v2` is left exactly as it was. So nobody starts again,
  a player's best is raised as their profile loads to what their save's beaten levels are worth
  (`StoryProgress.fromBeaten`). The Endless board is raised to the save's `endlessBest` the same
  way, so a lost write mends itself; its store and its scores are unchanged.
- `Config/Leaderboard.storyShape` pins the campaign's shape to the store's name, and
  `tests/StoryProgress.spec` fails with what to do when the campaign changes without it.
- Both boards moved to plan (12.5, 34), still one each side of the walk.

**Measured:** in Studio Play, by probe: two board models in the lobby (`Leaderboard`,
`EndlessLeaderboard`) and two SurfaceGuis, headed FARTHEST ADVENTURERS and HIGHEST ENDLESS FLOOR;
a profile with every level beaten read `1. <player>  Frostpeak Pass 6-10  15/15` with no run
played, and its YOU row "YOU: #1"; the Endless board's YOU row "NO RUN YET". Through the arrival
camera at 2364 x 1113 the two faces span x 241..915 and 1449..2123, inside the 193..2171 a 16:9
screen of that height shows (before: the right board's YOU row was cut at the screen's edge);
nothing else stands in either board's box. `tests/StoryProgress.spec` (+3) and `tests/Lobby.spec`
(+1); the in-Roblox suite passes, 1,624. **Not seen:** a phone, the live stores (Studio cannot
reach an ordered store, so each board showed this server's player only), a second player's row,
and a returning live player's first join under `_v3`.

---

## Nothing in the STORE cost less than 49 Robux, and nothing in it grew with the player (2026-12-06)

**Seen:** the owner: "come up with cheap robux bundles now", then "they need to scale with the
farthest arena reached", "Yes, build them", "also there should be a mythic weapon bundle for each
class as well that it a starter bundle for 99 robux", "a 1 time purchase", "make the bundles look
special".

**Cause:** the shelf was five gem packs from 49 Robux, one starter pack with Mossy Eggs and 2,000
coins whatever the buyer had reached, and three passes. A fixed coin or egg amount is worth 40
times less in Frostpeak Pass (an egg is 20,000 coins) than in the Mossy Glade (500).

**Done:** five deals at 19 to 39 Robux and a 99 Robux bundle for each of the four classes
(`Config/RobuxStore`). What they give is worked out for the buyer by `Util/BundleRules`: their best
egg and best crate, as a free prize's are (`Util/PrizeRules`); coins counted in that egg's price;
a class bundle's Mythic from the furthest crate they have reached. Gems stay fixed. The Daily Deal
is once a UTC day and a class bundle once a player (`StoreRules.dealt`, `.bought`, `.mark`; save
version 36). The server grants with the same rule the screen draws with
(`Server/Data/Purchases.give`), hatching and opening on the spot and showing what came out. The
STORE got a DEALS banner and a CLASS BUNDLES banner (`Util/StoreLayout`, `UI/RobuxStore`), EGG ODDS
and CRATE ODDS for the random ones (`UI/EggOdds.openCrate`), and now scrolls.

**Measured:** `tests/BundleRules.spec` (6 tests): a new player's bundle is the Mossy Glade's;
with every boss beaten the coins are the same number of eggs at the furthest egg's price and the
crate is a later one; coins never shrink as bosses fall; every deal is under 49 Robux and no
unlimited one beats the 120-gem pack's 2.45 gems a Robux; each open class has one bundle whose
Mythic is that class's, from its furthest crate; bought and daily marks come back out of a save.
`tests/StoreLayout.spec`: 16 shelves wide and upright, every piece on its banner and apart, every
buy button at least 60 by 190 sheet pixels. `tools/check.sh` clean.

Seen in Studio Play on a wide screen with everything unlocked (area 6): the strip scrolls (a
1,717-pixel strip in an 815-pixel window), DEALS shows 40K, 60K and 20K coins, and debug receipts
gave the Hunter's Bundle as 60 gems, 20,000 coins, 2 Frostpeak eggs and 2 area-6 crates, the
Ranger Bundle as 150 gems, 60,000 coins and the Aurora Bow (the same receipt sent twice: once),
after which it left the shelf, and the Daily Deal as 40 gems and 40,000 coins.

The nine products were created on the Creator Dashboard the same day (owner: "Use the
dashboard"; on sale, managed pricing off) and their ids are in `Config/RobuxStore`, so the buttons
show their prices. They have no dashboard icons yet. **Not seen:** a phone, a new player's
Mossy Glade amounts on screen (the specs hold them), a real Robux purchase.

---

## The STORE was two tabs of small cards; the Dex did not show a page's prize (2026-12-06)

**Seen:** the owner, with another game's shop open: "this is what i want my shop to look like",
"make everything more readable", "it should look like the shop from the game"; then "there should
be rewards for completing dex pages" and "where is the shop button at the bottom".
**Cause:** the STORE hid half of what it sells behind a tab, on cards a third of the panel wide. A
finished Dex page has paid a prize since 2026-11-14, but only REWARDS listed it: the Dex itself
said nothing. The phone's bottom bar had no way to the STORE but the small + by the gems.
**Fix:** the STORE is one panel of wide banners, everything on show at once (`Util/StoreLayout`,
`UI/RobuxStore`): STARTER PACK with what it gives, GEMS with a column a pack, PASSES with a column
a pass, each over its own green button. Every Dex page has a PAGE PRIZE strip along its foot: what
it pays, how far along it is, and CLAIM when it is finished (`UI/DexScreen`; the server judges it
as before). SHOP took SETTINGS's place in the phone's bottom bar (the owner chose the swap), and
settings is a cog under the wallet (`UI/LobbyBar`, `UI/LobbyHud`).
**Tried and put back the same day:** the hatchery and the Blacksmith's crates as a one-at-a-time
showcase ("i dont like that actually for the crates and pets, change it back to the other one").
**Measured:** `tests/StoreLayout.spec` (2: every banner on the panel, every piece on its banner
and apart, buttons a finger tall, wide and upright, with the starter pack or without) passes under
Lune with the RobuxStore, LobbyHud, Gifts and DexBook specs (53 tests).
**Seen in Studio (wide screen):** the STORE, and the Mossy Glade enemies page with its prize strip.
**Not seen:** either on an upright phone; the bottom bar's SHOP and the cog (touch only); CLAIM
pressed on a finished page.

## On a phone the egg and chest openings were small (2026-12-02)

**Seen:** the owner, on their own phone: "make the models on the phone bigger", "models for opening
eggs", "the icons and the eggs and chests themselves".
**Cause:** the hatch and crate reveal (`UI/Reveal`) is laid out on a 1920 x 1080 canvas fitted to
the screen at 16:9. On a phone held upright that canvas is the phone's width and a quarter of its
height: one egg came to about 100 points across on a 402-point phone, three in a row about 70, and
the prize's picture with them.
**Fix:** on a screen taller than wide the canvas zooms in until what a hatch shows (each egg or
chest with its banner, name and odds) fills the screen, and three stand in a column instead of a
row (`Util/RevealLayout`). On a 402 x 874 phone one egg is now about 240 points across and each of
three about 150. Confetti and the edges of the light rays fall off the screen; nothing else does.
A computer, a television and a sideways screen are as they were.
**Measured:** `tests/RevealLayout.spec` lays out one and three at four upright sizes (402 x 874,
360 x 800, 375 x 667, 768 x 1024) and finds every egg's banner, name and odds on screen and the
eggs apart; a wider screen keeps the old spots. Passes under Lune.
**Not seen:** the reveal itself in Studio or on a phone.

## On a phone the lobby's buttons overlapped (2026-12-02)

**Seen:** the owner, on their own phone: "the buttons are overlapping on the phone, i dont like
the vertical layout for the lobby". Offered a bottom bar or holding the phone sideways in the
lobby, they chose "Bottom bar".
**Cause:** on an upright phone REWARDS, BADGES and the playtime gift stood in a column at the left
on the 16:9 station sheet, which an upright screen shrinks to about 0.37 points a pixel, and the
SETTINGS rail stood at the left in points, 112 above the middle. On a 402 x 874 phone the gift
came to about 270 to 361 points down and SETTINGS to 325 to 393, both at the left edge: one over
the other. Nothing checked the lobby's pieces against each other; each module placed its own.
**Fix:** on a touch layout (a phone, or any screen held upright: `StationScreen.touchLayout`) the
lobby has one row along the bottom, REWARDS, BADGES, a big PLAY, PARTY and SETTINGS, round buttons
with a word under each (`UI/LobbyBar`, laid out by `Util/LobbyBarRules`, sizes in
`Config/LobbyHud.bar`). The gift is a clock over REWARDS that says GIFT! and pulses REWARDS once a
gift opens (a press then opens the GIFTS tab); REWARDS keeps its red count and PARTY its green one.
The station button stands over the bar and JUMP and SPRINT over that, at the right. The old
buttons put themselves away on a touch layout; a computer, a television and a tablet held
sideways are as they were. The party's member card under PARTY is not on the bar (the count is).
**Measured:** `tests/LobbyHud.spec` lays the bar out at eight sizes from 320 x 568 to 768 x 1000
and finds no two of the five buttons, the station button, JUMP and SPRINT closer than 3 points,
each round button at least 56 points wide and PLAY the widest. Drawn outside Studio from the same
rules (Lune and PIL) at the iPhone 17 Pro's safe area (402 x 778) and the Galaxy A06's (360 x 728):
the smallest gap is 6 points, between REWARDS and BADGES; PLAY is 116 and 96 points wide.
**Not seen:** the bar in Studio or on a phone (Studio had no place open and computer use was
declined while the owner was away); the in-Roblox suite was not run.

## Three leftovers of the console pass, and the cards left over the lobby (2026-12-01)

**Seen:** the three things `docs/CONSOLE.md` listed as not done after the console pass, at the
owner's "Yes, fix them"; and a fourth found testing the first.

### 1. SKIP TUTORIAL has no gamepad button

**Fix:** hold B for 0.8 s (`PadRules.HOLD`). The button reads HOLD TO SKIP beside the controller's
own picture of B while a gamepad is in use, and fills along its foot as B is held. A hold, because
a tap of B is the way out of every other screen; and not under the cards or a tip, where a pointer
cannot press SKIP either.
**Measured:** a 0.2 s tap: still in the tutorial. A 1.3 s hold under the opening hand: still in
the tutorial. The same hold in the room: the lobby, 0.8 s after the press.

### 2. After that skip, LEVEL UP! and its three cards stay drawn over the lobby

**Seen:** the first version of the hold worked under the cards, and the hand of the run just left
stayed up in the lobby, over PLAY and the rest, with the run's pause still set.
**Cause:** nothing puts the card screen away when a run is left; it is put away when a card is
picked or the character dies. A pointer cannot leave a run from under the cards (they take its
clicks), so it had never happened.
**Fix:** the lobby arriving puts the cards away and lifts their pause (`Main.client`, on
`InLobby`), whatever left the run.
**Measured:** `DraftScreen.Enabled` false in the lobby after a skip.

### 3. On a television the corner pieces sit 8 to 16 pixels from the edge

**Fix:** `UI/TvSafe`: on the ten-foot interface, a 2.5% margin on the screens with a piece at an
edge (`docs/CONSOLE.md`, "A television's edge").
**Measured:** at 1920 x 1080 the lobby's nearest button to each edge stands 55 pixels from the
left (was 8), 71 from the right (26), 39 from the bottom (17); the story's SKIP 63 and 42 from the right and
top (16, 16).

### 4. A picture changed over the REVIVE offer a moment after it came up (live, 2026-11-30, once)

**Not reproduced.** Recorded frame by frame in Studio, every picture on a layer at or over the end
screen for the offer's first 102 frames: DEFEAT's art, its hero, and the offer's own winged heart,
from frame 1. Nothing else is ever drawn there.
**What the code could do:** neither offer's picture was fetched ahead of time, and a run's own
server skips the lobby's preload, so on a first live defeat the panel came up with its picture
still on the way. `RobuxOffer.start` now fetches both. This closes the one late-arriving picture
there is; it is not proof that what was seen live was that.

In-Roblox tests: 1522 pass.

## On a console: A did nothing on the title, and the character walked on by itself (2026-12-01)

**Seen:** in Studio as a PS5 with a controller's own presses (`docs/CONSOLE.md` says how), on the
owner's "do in depth run throughs on console and make sure there are no bugs". Nobody had played with a
gamepad alone before. Nine things, all from two causes: Roblox moves a gamepad's selection by its own
rules, and almost no screen had been given a gamepad's buttons.

### 1. On the title, A does not begin the adventure

**Cause:** the title asked for the selection once, as its button came up
(`GuiService.SelectedObject = hit`), one frame before the button was visible. Roblox refuses a button it
is not drawing ("Setting GuiService.SelectedObject to invalid GuiObject", twice in the log) and gives the
selection to the nearest one it is: the SETTINGS gear, hidden under the title's picture. A opened
Settings behind the title. The story's SKIP asked the same way.
**Fix:** `UI/PadFocus` holds the selection on the screen that is open, every frame, instead of asking
once. The two one-time asks are gone.
**Measured:** selection on BEGIN ADVENTURE from the frame the button shows (6.6 s in) to the press; A
began; SKIP selected 0.6 s into the story; A skipped.

### 2. One push of the stick and the character walks for ever, and never fires

**Cause:** `MoveController` remembered the left stick from `InputChanged`. A stick coming back to rest
is reported as `InputEnded` with no last change, so the last push was never taken back. Measured: the
stick's own input object read (0, 0), state End, while `Humanoid.MoveDirection` was still (-1, 0, 0),
the character against a wall. An archer that is moving never fires, so this is the whole game stopping.
A real stick sweeps back through small values and usually hides this; one let go sharply would not.
**Fix:** the stick is read where it is, each frame, from Roblox's own input object
(`MoveController.padStick`); not at all while a screen's selection or Roblox's menu has it.
**Measured:** a 0.4 s push walked 8.4 studs and stopped, `MoveDirection` (0, 0); with Roblox's menu
open, a 0.7 s push moved nothing.

### 3. No way to open a station, the lobby's buttons or the run's MENU

**Cause:** stations open on E, and every HUD button needs a pointer. Roblox's own SELECT would reach
them, which no player is told.
**Fix:** Y opens the station the prompt names and the run's MENU; the D-pad puts the selection on the
lobby's buttons, PLAY first, and B takes it away again. Each shows the controller's own picture of its
button while a gamepad is in use.
**Measured:** D-pad up, then up four times: PLAY, the gift, SETTINGS, BADGES, REWARDS; right three: the
+, LIVE, PARTY; B: nothing selected, and the stick walked. Y opened Gear, the Hatchery and the Dex Hall
from their prompts; Y opened LEAVE THE RUN? with KEEP PLAYING selected.

### 4. Most screens cannot be closed

**Cause:** Escape closed them. B was handled on two screens.
**Fix:** the kit's X (`Chunky.close`) and the station screens' back arrow tell `PadFocus` what they do,
and B does it: every screen with either, with no code of its own.
**Measured:** B closed Rewards, Badges, Settings, Party, the Store, Gear, an item's card (back to the
tile it came from), the Hatchery, the Dex Hall, the Blacksmith, the area list, LEAVE THE RUN? and the
REVIVE offer (as NO THANKS).

### 5. In the Gear screen the selection stops on the list

**Cause:** a `ScrollingFrame` is selectable. The D-pad stopped on the grid itself, where A does nothing
(and, unprocessed, was a jump).
**Fix:** `PadFocus` makes the lists on an open screen unselectable; the selection goes to the tiles and
Roblox scrolls to the one selected. An item card's click catcher and dimmer are unselectable too, so the
card opens on EQUIP.
**Measured:** down from the tabs went into the tiles, four rows down scrolled the grid, A opened the
card, B went back to the same tile.

### 6. The tutorial names the wrong controls

**Cause:** "PICK A CARD WITH THE LEFT STICK, THEN PRESS A": only the D-pad moved the cards, and a
PlayStation's bottom button is not A.
**Fix:** the left stick moves the cards too, one step a push. The word comes from the controller
(`PadFocus.word`): X on a PlayStation.
**Measured:** a push right raised the third card; the prompt read THEN PRESS X on the PS5.

### 7. A selected button hangs out of its panel

**Cause:** a gamepad's selection reads as Hover for as long as it stands, and the kit swells a hovered
button 8%. KEEP PLAYING, selected, stood about 50 pixels past the panel's edge, outside Roblox's box.
**Fix:** 2% while selected by a gamepad (`Kit.pressFx`).

### 8. The selection jumps to the top of a screen that redraws

**Cause:** a station screen draws itself again when the profile changes; the selected button is
destroyed with the rest.
**Fix:** `PadFocus` remembers where the selection stood and takes the button now nearest that spot
(`PadRules.nearest`).

### 9. The cards come up for a mouse after the game comes back to the front

**Cause:** `GetLastInputType` says Focus when the window comes forward, on a console too, and the cards
(and `Kit.gamepadInUse`) asked it.
**Fix:** `PadFocus.inUse` keeps count and does not take Focus for a change of device.

**Not seen:** a real console or controller; a television's overscan; the rest of
`docs/CONSOLE.md`'s "Not seen, and not settled". In-Roblox tests: 1520 pass.

## Co-op: one player away from the keyboard held the run at a card screen or a checkpoint (2026-11-28)

**Seen:** not on live; the bored-quitter and speedrunner passes of the four-playtester pass both read it
out of the code, and it was left as the one decision for the owner ("Yes, add it", the same day). A card
screen holds the world for everybody (`RunSession.anyChoosing`) and so does an Endless checkpoint until
every living player has picked; neither had a clock, so a teammate who walked away with one open stopped
the run for as long as they were gone. The other player saw a room standing still, with nothing to say
why, and BACK TO LOBBY was the only way on.

**Fix:** co-op's idle clock (`Shared/Util/IdlePick`, `docs/COOP.md` "The idle clock"). With more than
one player in the run, the server answers a card screen 30 s after it opens (the rarest card, the
leftmost of equals) and a checkpoint 30 s after it opens (FULL HEAL; never the bank, never the cache),
through the same functions a pressed pick goes through. The chooser is counted down for the last ten
seconds over the screen's own heading, the teammate is told who the run waits for, and a line says what
was picked. Alone nothing is timed, and that is counted by who is in the run now: a player whose
teammate has left is alone.

**Two things found building it.** `label.TextWrapped = false` on a `Kit.label` turns its `TextScaled`
off, and the words drew 8 pixels tall: leave the wrap alone. And there is no free strip on a card
screen (on a phone its panel starts 8 pixels from the top), so the countdown stands on the panel's
heading, the one place that covers no card (`DraftScreen.headingBox`).

**Measured:** `tests/IdlePick.spec` (8 tests: the pick, the gift, the seconds, the line, and that every
card in the game has a tier to pick by); the suite 1456 of 1456 in Studio. Played in Studio with
`IdlePickSolo` (Studio's Play has one player): a hand of two Rares and an Uncommon left alone showed
PICKING FOR YOU IN 9 over LEVEL UP!, was answered at 30 s with the leftmost Rare, said PICKED FOR YOU:
BLOODTHIRST, and the run went on; twice more on other hands.

**Not played:** the checkpoint's clock (Endless is behind 1-10 on Studio's fresh profile) and the
WAITING FOR line (it needs a second player). Both are on the tracker for the owner and a friend.

---

## The four-playtester pass: a speedrunner, a hacker, a button-mashing kid and a bored quitter (2026-11-28)

**Seen:** nothing on live yet. The owner asked for four fake players to try to break the game "before a real
player does". Studio was booked, so each played by reading the code as its persona (every skip, every remote
with hostile arguments, every button mashed, every moment to idle or quit at) and each finding was then read
again against the code before anything was changed. Thirteen were real; they are listed by what a player
would have seen. The four reports as they came in are in `docs/PLAYTEST-FOUR-PLAYERS.md`.

**Soulstones bought any area's crate.** `SoulstoneBuy("Crate", "4", 5)` opened Bogheart's crate, Mythic and
all, for a player who had beaten nothing: `SoulstoneShopRules.offers` asked `EggRules.open` of an egg but
nothing of a crate. It now asks `ShopRules.crateOpen`, as the coin crate does (`tests/SoulstoneShop.spec`:
"a crate waits on what the coin crate waits on").

**Walking into a portal did nothing while somebody sat on the title screen.** `Main`'s Heartbeat returned
for `RunSession.anyAtTitle()` before the lobby block that opens portal screens, so in the public lobby one
player on the title (or away from the keyboard there) shut every other player's portals; PLAY still worked.
The title hold now applies only out of the lobby. Found by two of the four on their own.

**"Your progress is still saving from your last server", for ten minutes, after quitting on the loading
screen.** `PlayerData.load` took the save's lock, saw the player had gone, and returned: no entry, so the
leaving save had nothing to release, and the lock stood for `SaveLock.STALE`. It is let go now (`letGo`), and
no lock is taken for a player who left during the wait between tries. The leaving save itself was one call;
a failed or throttled one lost the end of the session and kept the lock. It is tried up to four times, two
seconds apart, and stops if the player is back on the same server.

**A returning player put through the story and the tutorial again.** Joining while the last server still
held their save gave no profile in the 8 s `routeJoin` waits, and no profile "owes the tutorial". No profile
now shows the title here; BEGIN ADVENTURE asks again with the profile in.

**DEFEAT's and Victory's buttons dead for good (co-op).** A press the server refuses says nothing back (TRY
AGAIN under a teammate's revive prompt) and `pressed` was never cleared; BACK TO LOBBY shares it. Still up
three seconds after a press was sent, the screen takes another. Found by two of the four.

**Reset Character was a full heal.** Roblox brings a new body and `bindCharacter` gave it full health and
`alive`, mid-boss, and a downed player stood themselves up. A body lost while alive now hands its health to
the next one, one back while down stays down, and the client turns Reset Character off.

**A teammate leaving at an Endless checkpoint left the run there for good.** The "everyone has picked" check
ran only inside a pick. It runs again when a player leaves.

**A dead player could keep TRY AGAIN shut.** Each `StoreBuy("Revive")` pushed the revive hold another 30 s.
The hold now ends no later than two prompts' worth after the death.

**PLAY's screen stuck on STARTING... with no way back.** A teleport that failed after `TeleportAsync`
returned cleared the server's `busy` but told the client nothing. `Party` sends its COULD NOT START notice
for it, `PortalScreen` listens for that, and STARTING... gives up after 30 s on its own.

**A mashed Soulstone button bought three times a second.** Each tap was its own purchase, each paid and
granted, only the last shown; the prize's shade let taps through to the buttons behind. One purchase at a
time until its prize is back, and the shade takes its taps.

**Robux buttons arrived under a mashing finger.** REVIVE pops in 1.2 s after DEFEAT and the Starter Pack on
BACK TO LOBBY, and a tap opened Roblox's prompt. An offer's Robux button takes no tap for its first 0.9 s,
the Starter Pack's BUY asks once per three seconds, and the server shows a player one prompt a second at
most.

**A teammate's NEXT LEVEL threw away the chests you had not opened (co-op).** The run moved on and the
screen went with it. `VictoryChests.settle` opens one of the three for each such player as the run restarts
or leaves for the lobby.

**Smaller.** A reveal that throws no longer leaves every station and the end screen waiting on it
(`Reveal.present`). A redeal's fall-back no longer puts the old hand back up over a death. `PetCombat.forget`
had no caller; a player who left with pets out was kept for the life of the server.

**Read and left as they are.** Anyone in a co-op run may press BACK TO LOBBY for the party, and BANK &
LEAVE at a checkpoint ends the run for both: written down as meant (`RoomController.holdForRevive`: "BACK TO LOBBY is anyone's to press";
`endlessPick`: banking "ends the run as a win"). A
draft or a checkpoint waits on an idle teammate with no clock, the known caveat (since built: the
entry above). Chests unopened when a
player closes the game are not owed (`Run/VictoryChests`' header). The invite reward by a made-up launch
link and the code-guess limit resetting on rejoin are worth little and were not changed. No fail-safe for an
enemy stuck out of reach was added: none of the four found one that can get there, and the bot's run-throughs
never met one.

**Measured (Studio, 2026-11-28, the branch synced whole):** in-Roblox suite 1448 of 1448. In Play: the
client's `ResetButtonCallback` reads false; the Soulstone shop sells a new Ranger Mossy Glade's crate and
not Thornwood's, the Drowned Village's, Bogheart's or the Windswept Cliffs', and each once its lock is
beaten; `RunSession`'s bind and unbind on a session of their own: a body lost at 100 of 225 in a run comes
back at 100, one back after a real death at 225, one back while down stays down, one swapped in the lobby
at 60 comes back at 225. No client errors in the Play. **Not played:** the co-op and teleport cases (a
second player at the title, a teammate's revive prompt, a checkpoint leaver, a failed teleport, a save
that fails as a player leaves); Studio's Play has one player and no teleports, so those are read and
typed, not seen.

**What held up:** all 54 inbound remotes were read by the hacker; no price or amount is taken from a client,
every claim is marked before it pays, receipts are idempotent and no Debug remote answers outside Studio.
The run's steps are the server's: there is no remote for "next room" or "run complete".

---

## Four Bogheart enemies drawn bare, six Drowned weapons with no glow, Blaze's "Arrows" on melee cards (2026-11-26)

**Seen:** the content sweep (Studio, every upgrade per class, every weapon, pet and enemy, a window each, its
errors, sounds and effects recorded). Grandmother Gulp's window logged `ContentId: rbxassetid://124939475424728
failed ... No asset content representation found`; Spore Puff, Glowcap and Shellback share the fault (the
2026-11 run-through's item 4). The Drowned Village's three Legendaries and three Mythics showed no aura in hand.
The Assassin was offered Blaze reading "Arrows set enemies on fire."
**Cause:** the four textures are the colour maps Studio's 3D importer uploaded for SurfaceAppearances
(`tripo_material_...`); Roblox has no picture of them it can draw as a mesh's `TextureID`. Ordinary uploads
(Old Tollcrab's `base_color_texture`) work. The Drowned rows were the only textured set the weapon generator
wrote without `aura`, and a Mythic's `rainbow` lights a Gems part a single textured mesh does not have.
**Fix:** the imports' SurfaceAppearances are kept in the place under `ReplicatedStorage.EnemySurfaces`, named by
colour-map id; `EnemyModel` puts a copy on the part instead of the `TextureID`, and `RoomPreload` stops fetching
those ids. Studio: Spore Puff, Glowcap and Shellback wear theirs (captured). The Drowned rows pass `aura`, teal as
the area's daggers (Legendary 70,220,200; Mythic 90,240,225). Blaze reads "Your hits set enemies on fire."
Not bugs, though the sweep first flagged them: Soul Chain on arrows, the melee swing sounds, Wind Arrows' gust
(it needs an enemy shot to blow away). Each was the harness, checked again the way a player plays.

---

## Room 1 showed the player's ring but no body, again: the body was under the floor (2026-11-26)

**Seen:** Claude's live playtest of version 1155: 1-2 from the lobby, a card draft, and the room cleared with only
the cyan ring where the player stood. The server console: the character was whole (21 parts, none hidden) at
y -14, standing on `Lobby.Lawn` (y -17.9) straight under `ArenaSpawn` (0, 4, 23). Version 1154 had shown the body.
**Cause:** a race, not the camera fade of #673. The run server puts the body on the start as room 1 is built, but
a body is moved by its own player's client, and that client can drop it through a floor it has not been sent yet.
The run server's lobby lawn caught it 18 studs down, under the arena, where the floor hid it; nothing put it back,
and its arrows still cleared the room from below.
**Fix:** `RoomController.step` puts any root below `FallRescue.BELOW` (y -6; a standing root is at about 3, the
floor's top at 0) back on the start. Studio: a root moved to y -14 in a run was standing at y 3.9 within 0.25 s.
`tests/FallRescue.spec`.

---

## Back from a run, the lobby sent the player away: "still saving from your last server" (2026-11-25)

**Seen:** Claude's live playtest of version 1154: 1-2 lost, TRY AGAIN, MENU, BACK TO LOBBY. The lobby came up with
0 coins, 0 gems and no pet, and about 25 s later Roblox said "You have been kicked ... Your progress is still saving
from your last server. Please rejoin in a minute. (Error Code: 267)". The same trip had worked in version 1151.
**Cause:** a race in the session lock (`Data/PlayerData`). The run server lets the lock go with its last save as the
player leaves, but until that save returns the player's entry is still there, and the 6 s autosave could queue one
more save behind it. Saves wrote whenever the lock was empty or their own, so that late autosave took the lock
back, with nobody left to let it go. The lobby could not load the record for `STALE` (10 minutes), waited its six
tries (about 24 s) and kicked the player.
**Fix:** `Data/SaveLock` holds the rule: a save writes only over a record this server holds, never over an empty
lock (it let it go) or another server's. A leaving player's entry is marked, so no autosave follows the release.
The lobby now waits about 40 s for a last server still letting go. `tests/SaveLock.spec`.
**Not measured:** Studio has no DataStores (profiles live in memory), so the race cannot be played there; it needs a
live trip back after the next publish. A lock left by the old code clears itself within 10 minutes.

## The player is a ring with no body in a run's first room (2026-11-25)

**Seen:** the owner's live playtest after publishing: "where is the player model" (a screenshot of room 1:
the cyan ring, the lit path to the exit, no character). Claude's live run the same day: invisible in room 1
on the run's server, visible by room 2.
**Cause:** Roblox's own camera fades the local character (`LocalTransparencyModifier` 1) when it comes
close to the head: zoomed to first person in the lobby, or just spawned on a run's server, where the lobby
camera is Roblox's until the stage begins. `Camera/TopDownCamera` then switches to Scriptable, and Roblox
stops updating that fade, so it stayed on.
**Fix:** each time the top-down camera takes over, it sets `LocalTransparencyModifier` back to 0 on every
part and decal of the character, except a part that hides itself on purpose (`LiveString`, `Fx/BowString`).
**Measured:** Studio Play: zoomed to first person in the lobby, the body parts read 1.00; started 1-1 from
there: 1.00 before the fix, 0.00 after.
**Then (live version 1151, the same day):** still a ring with no body in room 1, so the one-time unfade was
not enough. Roblox's camera learns of the switch to Scriptable through a deferred signal, so it can run
one more frame after the unfade and fade the body again, and nothing then took it off. The top-down camera
now also unfades on any frame it finds the head faded (Roblox fades every part by the same amount).
Not yet seen live: needs the owner's next publish.

## Twenty seconds on a bare green plane after a level starts (2026-11-25)

**Seen:** Claude's live playtest of version 1146 (the owner's account, CONTINUE 1-2): TRAVELLING..., the
trip, then about 20 s of flat green ground under the run's HUD before the level drew. Part of the owner's
"the game keeps restarting".
**Cause:** on arrival at a run's own server the client skips the title (`IntroCutscene.skipped`) and
lifted the loading screen at once, while the server was still loading the save, waiting for the party
(`Coop.arrivalWait`) and building the first room. Only an area's first level had a cover of its own
(`AreaLoading`). Studio plays runs in place, so it never showed.
**Fix:** `Main.client`: sent to a run (teleport data with `portal` or `tutorial`), the loading screen holds
until `Workspace.InLobby` turns false (the run is under way), 40 s at most, short of its own "TAKING A
WHILE" line. A trip back to the lobby lifted at once and stood about 8 s on the same green plane, so it
now holds until the server has put the player in the lobby (`RunSession.ARRIVED`), 40 s at most (#671).
**Measured:** live only (Studio cannot teleport): the owner's next playtest after publishing.

## A big web and random models in the middle of the live game's levels (2026-11-20)

**Seen:** the owner's live playtest (published version 1132): "there is a big web in the middle",
"there are also random models in the level".
**Cause:** the place published from Studio carried about 105 instances other sessions had left in
the Edit Workspace: `TripoImports`, render rigs (`Scene`, `AuxScene`), weapon previews, 27 pet-effect
previews (`fx_pet_*`, among them a 28-stud `fx_pet_crown_shockwave` ring and a 27-stud
`fx_pet_prism_beam`) and both Endless gates, 71 of them posed around the origin, which is where every
arena is built. Nothing in the repo puts anything in Workspace, so no gate could see them.
**Fix:** `Server/Util/WorldSweep` runs first in `Main.server`, before anything builds, and destroys every
child of Workspace but the Terrain, the Camera and a player's character, on the server's copy only
(the saved place is untouched), with a `[WorldSweep]` warning naming what went. Studio's Play does the
same, so a Studio playtest is what a live player sees. `tests/WorldSweep.spec`.
**Measured:** Studio Play on the dirty place: "[WorldSweep] removed 105 saved Workspace instances";
the client's Workspace holds only the game's own folders, and the tutorial arena shows nothing in
the middle. The live game changes only once main is published again.
**Then (the same day):** the owner also saw the live game "keep restarting". Version 1132 cannot be opened
to see whether a test autopilot (`RunBot`, `AutoPlay`) was in Studio when it was published, so a live
server now also keeps only the repo's own scripts (`WorldSweep.only`: `ServerScriptService.Server`,
`StarterPlayerScripts.Client`, `ReplicatedFirst.Loading`; StarterGui and StarterCharacterScripts empty),
before any player joins. Studio keeps its test scripts.
**Then (live version 1151):** that sweep also took Roblox's own `RbxCharacterSounds` (footsteps, jumps,
landings) out of StarterPlayerScripts, as its server log showed. `WorldSweep.ROBLOX_OWN` now names the
engine's own scripts (`RbxCharacterSounds`, `PlayerModule`, `PlayerScriptsLoader`, `Animate`, `Health`,
the legacy chat's three) and `only` always keeps them. `tests/WorldSweep.spec`.

## Endless kills in two hits in the teens (2026-11-19)

**Seen:** the owner's playtest: "in endless i only died in the teens and i got 2 shot, the enemies do way too much damage".

**Cause:** Endless's damage curve started at 0.7x and rose 3% a floor, so floor 15 hit at 1.06x. Floors 11 to 20 use Thornwood's roster, whose Bramble Lurker fires five 56s and Burr Thistle three 45s, and Endless opens straight after 1-10, so the player has only Mossy Glade gear: one close Lurker volley was up to about 300 damage against the Ranger's 225 health.

**Fix:** `Balance.Endless.damageStart` 0.7 to 0.5, which cuts every floor's damage by 29% (floor 15 now 0.76x, floor 20 0.88x). Health and the rate are unchanged, so health still outgrows damage at every depth.

**Measured:** `tests/Endless.spec` pins the new start and floor 15's value, and still holds health at or above damage on all 200 floors. Not yet replayed by the owner.

## Tapping an item in the gear screen tints the whole screen, its card too (2026-11-19)

**Seen:** the owner: clicking an item in the gear screen "makes the screen tinted".

**Cause:** the dark behind the item card (`GearScreen.darken`, #611) was a child of the card's shade at the shade's ZIndex, 100. The gear screen is Sibling-ordered and the card's pieces are its siblings at ZIndex 3 to 14, so the dark was drawn over the card as well as behind it.

**Fix:** the dark's ZIndex is 0, under every piece of the card, as the end screen's dim already is.

**Measured:** gates and the in-Roblox suite pass. The card was not seen on screen: the gear station would not open by probe in Studio.

## Late in a run, most arrows and orbs are invisible (2026-11-19)

**Seen:** a playtest stacking arrow cards on the Glade Spirit Bow (Multishot x2, Diagonal x2, Front x2, Side, Rear, Ricochet, Piercing, Bouncy Wall, Double Shot) put 400 shots in flight at once, the strong device's `maxRenderedProjectiles`. The shots' beam pool sat at its cap of 700.

**Cause:** since the projectile shots (#651 to #656) a carded weapon's flight part is built unseen and `Fx/Shots/Play` draws it with pooled beams, newest first. Once the 700 beams were spent, `Painter` drew nothing more, so the older shots, about 360 of the 400, were not drawn at all, and every one of them was still drawn in Lua first.

**Fix:** once the pool is full, `Play.draw` stops drawing and shows the shot's own flight part instead, a small block lit in the weapon's main colour, hidden again when there are beams to spare or when the shot stops (its part goes back to the renderer's pool unseen). Nothing past the pool is drawn in Lua.

**Measured:** the same stress in Studio: 400 shots in flight, 700 beams in use, up to 366 shots shown by their flight parts and none unseen; no errors logged. Every one of the 49 bows and staves and 55 blades was fired or swung in the sandbox the same day with its own drawing and no fallback.

---

## A tournament pick could take the Nebula, Petalfall or Wishcutter Blade (2026-11-19)

**Symptom:** found in review of PR #658, not by a player. The weekly tournament's PICK A SET WEAPON
panel offered every themed set weapon not owned, so a top-ten player could take the Nebula Blade,
the Petalfall Blade or the Wishcutter Blade, which are Endless room 100's and the season pass's
rewards (PR #650, #658) and are never sold.
**What was wrong:** `TournamentRules.pickable` kept any catalog entry with a `set`; it never looked at
`earned`, and the server's `catalogItems` did not pass it. The panel (`UI/TournamentPrize`) listed
every set entry the same way.
**What was done:** `pickable` skips an entry that is `earned`, and `Wallet`'s `catalogItems` copies
`earned`, so both the pick and the "nothing left to pick, pay gems" count leave the three blades out.
On the panel they keep their place in their set's row, captioned REWARD and not pressable; a tap
names where they are earned (`howEarned`).
**Measured:** `tests/TournamentRules.spec` "a pick never takes a reward weapon": none of the three is
in the real catalog's picks, the Orbit Bow still is. See the PR for the Studio check.

---

## The Starter Pack sold eggs to players Roblox restricts, and showed no odds (2026-11-19)

**Symptom:** found in the release check, not by a player. Roblox's paid random items policy
(create.roblox.com/docs/production/monetization/paid-random-items, read 2026-11-19) counts an egg
bought with Robux, or with a currency Robux can buy, as a paid random item: its outcomes and their
odds must be shown before the purchase, adding up to 100% or rounded with a line that says so, and a
player whose `ArePaidRandomItemsRestricted` is true must not be able to buy one.
**What was wrong:** the Starter Pack (99 Robux: 500 gems, 3 Mossy Eggs, 2,000 coins) was not
`paidRandom`, so a restricted player was offered it on the STORE and after their second win, and the
server would prompt it. Neither the STORE tile nor the offer showed the Mossy Egg's odds. The
hatchery's and blacksmith's odds were rounded to one place ("59.2%") with no rounding line, so the
printed numbers did not always add to 100%.
**What was done** (owner, 2026-11-19: "Yes to all three"): the Starter Pack is `paidRandom`, so
`StoreRules.shelf` leaves it off a restricted (or not yet answered) player's shelf, `canPrompt`
refuses it and `Purchases.offerStarter` never owes it to them, as the Server Luck already was. ODDS
on its STORE tile and its after-win offer opens `UI/EggOdds`: every pet, its rarity and chance,
the luck running now included. Every printed chance is four significant figures (`Util/OddsText`)
with "ODDS ARE ROUNDED, SO THEY MAY NOT ADD UP TO EXACTLY 100%" under the hatchery's and the
blacksmith's grid and the odds panel. 2X COINS and VIP stay on sale to everyone (they sell no coins).
**Measured:** `tests/OddsText.spec` (every egg at luck 1 to 3 and every crate for every class:
printed odds within rounding of 100%) and `tests/RobuxStore.spec` (the pack off the shelf and
unpromptable for restricted and unknown, on it otherwise; every product with eggs or luck is
`paidRandom`); 1,315 in-Roblox tests pass. Seen in Studio: the ODDS button on the STORE tile and the
offer, and the Mossy Egg's panel (eight pets, 26.75% + 26.75% + 24.00% + 12.00% + 6.000% + 1.750% +
1.750% + 1.000% = 100%). **Not seen:** the rounding line on the hatchery card (the station would not
open by probe), phone size.

---

## The same pet looks different on the egg screen, the Gear screen and the Dex (2026-11-19)

**Symptom:** owner: "MAKE SURE THE ICONS IN THE CHESTS, EGGS, GEAR SCREEN, AND DEX ARE ALL THE SAME".
A pet stood as its 3D model on the egg screen's odds, in the hatch reveal and on the Gear screen's
item card, but was a flat picture in the Dex, the Gear grid, the pet slots and the Endless prizes.

**Cause:** each screen chose its own picture. `Chunky.tile`, `Kit.rarityCard` and `UI/Reveal` drew
`Kit.petModel` whenever a caller passed a pet's key, and only some callers did. Weapons had two
sets as well: every screen asked `ShopAssets.weapons` first and fell back to the outlined
`GearAssets.weapons`, which lacked the 29 Drowned Village and Bogheart weapons, so the same lookup
was copied into eight modules waiting to drift.

**Fix:** `Util/ItemIcons` is the one place a screen asks (`weapon`, `pet`, `of`); the 3D pet path,
the outlined weapon set and the unused option C crate tiles are gone. `tests/ItemIcons.spec` wants
one uploaded picture for each of the 104 weapons and 37 pets and the Dex to agree; the `item
pictures` gate in `tools/check.sh` fails on a screen that reads the configs itself.

**Measured:** in Studio by probe, Mosslet is `rbxassetid://90863911704588` on the egg odds, the hatch
reveal, the Gear slot, grid and card, and the Dex; the egg screen, Gear PETS tab and Dex hold no pet
viewport. 1,316 in-Roblox tests pass.

---

## Two in-Roblox tests fail on the Bogheart Egg: "holds 0 guards", "has no area to scale its pets by" (2026-11-16)

**Symptom:** `PetGuard › exactly one pet in each egg guards: BogheartEgg holds 0 guards` and `PetPower ›
every hatchable pet that fights is near its rarity's band: BogheartEgg has no area to scale its pets by`,
on main since the egg opened (2026-11-06).

**Cause:** the tests, not the egg. The egg's pet that keeps its owner from harm is the Bog Beaver, whose
Mud Plaster is a coat that soaks damage and deliberately not a shell (`docs/PETS-BOGHEART.md`); the guard
test counted shells only. And the power test's table of which area each egg's pets are scaled by stopped
at Thornwood; the pets themselves were already on area 4's bands, held by name in the same file.

**Fix:** `tests/PetGuard.spec` asks for exactly one pet in each egg that protects, by a shell, a shelter
or a coat, and that it is the egg's Uncommon, and that no pet protects in two ways. `tests/PetPower.spec`
knows `BogheartEgg = 4`. No game code changed.

**Measured:** in Studio, 1179 passed and 0 failed (it was 1175 and 2).

---

## The every-class run-through's fifteen (2026-11-16)

Found by `docs/RUN-THROUGH-2026-11.md` (three classes through Mossy Glade, the three later areas, Endless);
the owner: "Fix all 15". Numbered as the report numbers them. Each was looked at in Studio on the branch
unless it says otherwise.

### 1. A new player's free crate is Bogheart's (a Ranger with an Epic bow at damage x1.99 after ten wins)

**Symptom:** class level 3's free crate gave a Ranger who had beaten nothing a Peatwood Bow; level 5's
free egg was a Bogheart egg; REWARDS' gift box drew Bogheart's picture.
**Cause:** `PrizeRules.crateIndex` took the furthest area with weapons for the class and never asked what
the player had reached; it was written when only Mossy Glade was stocked. `eggKey` asked `EggRules.open`,
which reads the launch switch, so in playtest every egg was open too.
**Fix:** both read the launch's gates as if the switch were on (`LaunchLocks.eggUnlock(egg, true)`,
`ShopRules.crateOpen(index, bossesBeaten, true)`): a shop may sell everything in playtest, a gift follows
progress. `crateIndex` takes the player's `bossesBeaten`; the server's one caller is
`EndlessPrizes.bestCrate`.
**Measured:** `tests/EndlessPrizes.spec`: a new player gets `MossyEgg` and crate 1 for every class, and no
area's prize comes before the boss it waits on, stepping through the areas. In Studio the gift box of a
profile with King Bloblin and the Broodmother beaten drew Thornwood's egg, not Bogheart's.

### 2. A weapon from a free crate stays in the bag

**Symptom:** after ten wins the Ranger still held the Twig Bow with an Epic, a Rare and an Uncommon bow owned.
**Cause:** the rule that puts a stronger weapon in hand (`Data/Shop` `takeUp`, 2026-11-14) was called for a
bought crate and the store only. Every free crate is rolled by `EndlessPrizes.crates`, which did not call it.
**Fix:** `EndlessPrizes.crates` hands what came out to `EndlessPrizes.takeUp` (set by `Data/Shop`, which
may require the room controller; this module may not). Outside the lobby `takeUp` now also sets the
session's weapon, so it is in hand from the next card or the next run rather than from the next join.
**Measured:** five Bogheart crates from the Soulstone shop during Thornwood 2-1: saved `equipped` went
Twig Bow to Sporestring Bow at once, the hand still held the Twig Bow in that run, and held the Sporestring
Bow on arriving in the lobby.

### 3. NEXT LEVEL on 1-10 puts you in the lobby

**Symptom:** VICTORY on an area's last level shows NEXT LEVEL; pressing it played the story beat and stood
the player in the lobby.
**Cause:** `RoomController.requestRestart` went to the lobby after a portal's last level, by a rule from
when Thornwood was one level.
**Fix:** `LevelUnlocks.nextArea`: the first level of the area after it, if everybody in the run may enter
that area (`LaunchLocks.portalOpen`). Only the last level of the last area built is won into the lobby,
and there the button says CONTINUE (`EndScreenRules.goesOn`).
**Measured:** 1-10 won in Studio, NEXT LEVEL, story beat skipped: `[Run] on to stage 20, Thornwood 2-1`,
4 s after the skip. Specs pin each built area leading to the next and Bogheart's 4-15 to the lobby.

### 4. "No asset content representation found" for four Bogheart textures: nothing is missing

**Symptom:** `ContentId: rbxassetid://86786943496634 failed ...` on entering Bogheart 4-1, and three more
in later levels, in two Plays.
**What it is:** the four ids are the colour textures of Spore Puff, Glowcap, Shellback and Grandmother
Gulp (`Config/EnemyDesigns`), 2048 x 2048 images from the Tripo imports. Roblox lists all four as approved
and active. In a third Play the lines did not come, `ContentProvider:PreloadAsync` answered Success for
each, and all three enemies drew fully textured (capture, 2026-11-16). So a first fetch sometimes fails
and a later one lands; **no code was changed.** If an enemy is ever seen white for more than a moment,
the answer is to upload the four maps again at 1024 (they are in the `low/*.glb` files of
`assets/concepts/blocky/enemies/tripo`).
**Also:** `rbxassetid://203785492 ... Asset type does not match requested type` on every join is a sound
by another creator that nothing in the place or the code refers to (every Sound, image, mesh, particle,
attribute and script searched, server and client): Roblox's own, not ours.

### 5. A first-time tip covers what it explains (class select, the STORE, the Hatchery)

**Symptom:** class select's tip lay over the Arcanist's and the Warden's LEVEL chips with its words in two
tiny lines; the STORE's lay over GEMS and PASSES; the Hatchery's stayed up over a hatch and the NEW DEX
ENTRY toast after it.
**Cause:** three things. A tip with no `Spot` stands under the top HUD, which on class select is the
cards. `TipRules.over` puts a card's foot on its screen's header, and where the panel is too near the top
of the screen the card is pushed down over the tabs instead. And a wide card's words stood under the TIP
tag, in the 32 points left over the OK.
**Fix:** class select asks with its CHOOSE YOUR CLASS plate as its `Spot`; `over` is given the panel's box
and goes round the panel (beside it, else under it) when it cannot reach up off it; `TipPlate.card` stands
a wide card's words beside the tag; a tip that holds nothing goes when a reveal starts (`Reveal.busy`).
A tip also waits until its header has stood still from one look to the next (`settled`): the profile
arriving redraws class select, and a card measured against the half-built title stood 645 points off.
**Measured:** class select, 2091 x 1113: tip y -42..118, cards from 203, the tip's middle on the plate's
(1045). STORE: the card at x 1607..1907 beside the panel (499..1591), tabs untouched. Words 22 points
where they were 13.

### 6. An egg's reveal plays with REWARDS still drawn under it

**Symptom:** "YOU HATCHED SOMETHING SPECIAL.." ran across CLAIM ALL's words.
**Fix:** `RewardsScreen` hides its canvas while its queue of reveals plays (`revealing or Reveal.busy()`),
as the Hatchery's stand is hidden for its own.
**Measured:** canvas `Visible` false through an egg reveal and a crate reveal one after the other, true
6 s later.

### 7. CHOOSE AN AREA: the NEXT UP card is bigger than the others and hangs out of the panel, with a white box round it

**Cause:** one cause for both. The screen put the gamepad selection on the NEXT UP card whenever a gamepad
was plugged in (`GamepadEnabled`), mouse or not; Roblox draws its white box round a selected button, and a
selected button's `GuiState` is Hover, which the kit answers by drawing it 8% bigger: 56 points on a card.
**Fix:** `Kit.gamepadInUse()` (the last input was a gamepad) decides, on this screen and the level
screen's PLAY. A card lifts 2% under the pointer, not 8% (`Chunky.press`'s `swell`).
**Measured:** gamepad enabled, last input the mouse: nothing selected, the card at scale 1, its ring's
foot at 995 with the panel's at 1007.

### 8. PICK A CHEST: the stars row is uneven, and Victory pokes out from behind

**Fix:** each star and its words are one group as wide as the words, the three groups centred with equal
gaps (they were three slots of one width); the dimmer under the panel is 0.14 see-through, not 0.4.
**Measured:** groups at x 586..722, 788..1175, 1241..1504: gaps of 66 and 66.

### 9. Gear: the pets run under PET 2's tile and the hero floats over the pedestal

**Cause:** the camera framed the box round hero and pets 15% wider than the frame, on the box's middle.
**Fix:** `portrait`'s `stand`: the camera aims down the hero's own middle line, keeps the group inside the
gap between the slot columns, and puts the soles on the pedestal. The pets stand beside the legs, the
third in front, at 0.36 of the hero's height.
**Measured:** by eye, with three pets: soles on the stone, nothing under a tile. The hero is smaller than
a hero with no pets, as before.

### 10. OPEN 1 WEAPON CRATE does not count a free crate

**Fix:** `EndlessPrizes.crates` tells `Rewards.note` ("crates"), as a bought crate does.
**Measured:** five crates: `questProgress.crate1` 0 to 1, `stats.crates` 0 to 5, `cratesOpened` 5.

### 11. The level card does not say what a missing star asks; Victory's trophy always has three stars

**Fix:** a beaten level short of a star shows its three stars and what the first dark one asks, where it
said CLEARED (`PortalScreen.starLine`). Victory's picture was cut into the trophy and its three stars
(`assets/ui/end_screens/split_victory_stars.py`, four pictures uploaded); `EndScreen.buildHero` draws the
stars, gold for as many as the level holds: the middle one, then left, then right.
**Measured:** by eye: with all three the trophy is the old picture exactly; with one or two the rest are
dark shapes.

### 12. The STORE's panel jumps between its tabs; the passes' lines are in small letters

**Fix:** the panel is as tall as its taller tab and a shorter tab stands in the middle; `PASS_LINES` in
capitals.

### 13. "[ModelAnimator] Boarlet's parts do not line up with BrambleSow (fit error 0.088)"

**Cause:** a model reaches a client over several frames. A node of several primitives is several parts of
one name, the fit reads only names that came in once, and with one of two here that name counts, at one
primitive's place. Fitted whole the same Boarlet's error is 0.0000 (measured at 60 frames a second, and
offline); the run-through's Studio ran at 15.
**Fix:** the server says how many parts ride the clips (`ModelClipParts`, `EnemyManager.clipParts`) and
`ModelAnimator.attach` leaves a model alone until that many are here, or 3 s have gone.
**Measured:** King Bloblin 72 of 72 parts driven, a Bramble Sow 37 of 37.

### 14. The Blacksmith's CRATES opens on BOWS for a Warden

**Fix:** each time the screen is opened afresh its chest is the played class's. **Measured:** a Warden's
opened on SWORDS.

### 15. At the exit the player is under the run HUD

**Fix:** `Balance.Camera.gateHud` (8 studs): following the player, the view goes that much further past
the north wall than the gate's own margin. Not added where the view is longer than the room.
**Measured:** at the gate (z -25) the player's head is at y 297 and the gatehouse's top at 202; the HUD's
lowest piece over the middle ends at 175.

---

## A weapon is pale (or dark) for a few seconds when first held (2026-11-14)

**Symptom:** a textured weapon (every Tripo one) shows as a bare mesh, pale in light and near black in
shade, for a few seconds after it is put in a hand, then its colours arrive. Seen in Studio on the
Golden Staff.

**Cause:** its texture was not in video memory. `Fx/LobbyPreload` fetched every weapon's in the
background and drew each for three frames, but dropped its warm set as a run began, which is when the
weapon is first held; nothing kept the held weapon's texture drawn.

**Fix:** `Fx/WeaponPreload` keeps warm the textures of every player's `Weapon` attribute and of this
player's saved `equipped`, lobby and run alike, and fetches every owned weapon's from the profile
(`Util/WeaponContent`). Checked in Studio by switching mid-run: a weapon kept warm was textured in the
capture taken straight after the switch, one that was not was still bare.

## "I did what it said and lost": two deaths in the tutorial, one half a second after ROOM CLEAR (2026-11-14)

**Seen** in the kid playtest (`docs/PLAYTEST-KID.md`), on a brand-new profile. Tutorial room 2: the
player walked straight in, stopped behind the log across the middle at (0, 7) and stood still, as the
prompt says. 40 arrows in 22 s, the Spitter at (-10, -1) still on 112 of 112, 14 hits taken, DEFEAT.
Tutorial room 5: CLEARED at 399.1 s, dead at 399.6 s from two seeds already in the air. TRY AGAIN there
starts the tutorial over from room 1.

**Wrong:** (1) room 2's one log, 11 studs wide on the centre line, stood between the spawn and the
room; a ray from the player to the Spitter hit `Arena.Blockers.Obstacle1`, so every arrow stopped on it
while its lobbed seeds did not. (2) `RoomController.step` went to Cleared with enemy shots still live
in `ProjectileSystem`; nothing removed them until the next room was built. (3) The tutorial could be
lost at all.

**Done:** room 2's logs are two, at x = +-10.5, the lane from the spawn open (`tests/Tutorial.spec`
keeps 4 studs clear either side of the centre line). As a fight is won, every enemy shot is dropped on
the server and `Remotes.ShotsParried` clears them on every client, in every level. In the tutorial a
hit never takes health under `Tutorial.healthFloor` (1).

**Measured** in Studio Play: walked into room 2's enemies without shooting; health fell to 1 of 225
and stayed there through 18 s of further hits, with no DEFEAT; then stood on the centre line and cleared
the room. Each clear sent `ShotsParried` and the recorder logged no `PlayerDamaged` after it (room 2 of
the tutorial, rooms 2 and 10 of 1-2, room 15 of 1-3).

**Also here**, from the same playtest: 1-2's first room killed a standing player in 11 s (four enemies
with a Spitter, against a bare bow) and DEFEAT then offered a 15 Robux revive 1.3 s later. 1-2's first
two rooms are slimes only now (`tools/glade_levels.py`), and no revive is sold in a run's first three
rooms (`RobuxStore.reviveFromRoom`; seen: none on a death in room 3, "buy" in room 4). A card taken
under REROLL's tip left the tip up and the run held for it: a `hold` tip now goes with its screen.

## The launch anti-exploit audit: a run held for ever by re-sending MENU, and thirteen remotes with no rate limit (2026-11-13)

Phase 10's audit (`docs/ROADMAP.md`) read every remote a client can fire at the server: 40 handlers
in `Main`, `Data/Hatchery`, `Shop`, `SoulstoneShop`, `Trails`, `Rewards`, `Settings` and `Run/Party`.

**What holds.** The server decides every outcome. No remote carries a hit, a damage number, a coin
total, a hatch or crate result, a merge, a trail, a reward or an unlock: shots, hits and deaths are
server→client only; `AbilityChosen` is an index into the hand the server dealt (`Loadout.choose`);
eggs, crates and their pity are rolled on the server and paid through `Wallet.pay`; merges, equips,
trails and the Soulstone shop check what the profile holds; rewards are judged from the profile and
the server's clock (`RewardRules`); a level, a boss and an area are only ever marked beaten by
`RoomController`; `PortalStart` checks the level is open and the player stands at that portal, and a
party's run server checks the leader's level again, since the teleport data passes through the
client. Every handler checks its arguments' types, and the number ones refuse NaN and fractions.
All 13 `Debug*` remotes (`DebugWallet`, `DebugGrant`, `DebugRoom`, `DebugSpawnEnemy`, `DebugDay`,
`DebugSoulstones`, `DebugForceMythic`, `DebugNextClass`, `DebugDown`, `DebugPetPreview`,
`DebugSandbox`, `DebugPet`, `DebugWeapon`) returned at once outside Studio.

**What was open, and is fixed.**
- *A run held for ever.* MENU's panel holds the world (`RunMenu`), capped at 60 s from the latest
  "open". A client that sent "open" once a minute held every player's run for ever, in co-op too,
  though the code said one player could not. Now a hold is a budget (`Util/MenuHold`): 60 s at most,
  spent while held and earned back at a quarter of a second a second while not, and a repeated
  "open" does not stretch it. Measured by `tests/MenuHold.spec`: a client sending "open" every second
  for ten minutes holds the run about a fifth of the time; ten seconds in the menu every 70 s is
  always held.
- *No rate limit on thirteen remotes* (`AbilityChosen`, `AbilityReroll`, `RunRestart`, `RunLobby`,
  `StorySeen`, `TipSeen`, `IntroBegin`, `PortalStart`, `EndlessPick`, `NewEnemySeen`, `RunMenu`,
  `RewardClaim`, `AreaLoaded` and the Debug ones). None paid anything twice, but a script could fire
  them as fast as the network allowed. Every client→server remote is now listened to in
  `Net/Inbound` only: a token bucket per player per remote (10 at once, then 5 a second; the settings
  20 and 10), drops logged once a minute per player and remote. `tools/check.sh` fails on an
  `OnServerEvent` anywhere else.
- *Debug remotes listened to on live servers.* Each one checked `RunService:IsStudio()` itself, so a
  new one that forgot would have been open. `Inbound.debug` now connects nothing outside Studio, and
  `Inbound.on` refuses a `Debug*` name (as does `check.sh`); the handlers' own checks stay.

**Left as it is, on purpose.** Positions are the client's, as Roblox makes them: a teleporting
client can dodge or reach a door sooner, but every door, portal and pickup is still checked on the
server. A co-op partner who never picks a card or never closes NEW ENEMY! holds the run, the known
co-op caveat in `RunSession.anyChoosing`; BACK TO LOBBY from any party member takes the party. Both
are design questions, not holes. `ChooseClass` can be sent again later and keeps the pet slots
(`SwitchClass` empties them); it pays nothing.

Measured: `tools/check.sh` green; in-Roblox suite 1013 passed, 2 failed (the known Bogheart Egg ones),
new `Throttle`, `MenuHold` and `Analytics` specs among the passes. In Play, 40 `RunMenu` asks at once
were cut at the limit with one `[Inbound]` line; the tutorial, a death, a hatch, a crate and a 1-1
left by BACK TO LOBBY each sent their analytics events, and Studio's `AnalyticsService` took every call.

---

## "ArcaneShield level 2 is no better than level 1" (2026-11-13, caught by the suite before shipping)

The in-Roblox suite failed `AbilityEffects › every card's level count matches its stat lines` on the new
Arcane Shield card, whose levels were the seconds before the shield comes back (10, then 7): a card's levels
must rise, because `Loadout` and the card's level pips read a bigger number as a better level. **Write a
cooldown card's level as a rate** (shields a second, 0.1 then 0.15) and turn it back into seconds where it is
used (`RunSession.applyDamage`: `1 / rate`). The stat line still says "Back every 10s". Not shipped; recorded
because the next cooldown card will meet the same test.

---

## DEFEAT said "LEVEL 18"; the lobby's buttons peeked out beside a portal's panel; the run's bars showed under DEFEAT (2026-11-13)

Found by the polish playthrough (owner: "play through everything and make sure everything is
polished, the ui looks good and is not blocking anything"), in Studio Play at 2091 x 1113.

- **"LEVEL 18" on DEFEAT after the Drowned Village.** The end screen's tab fell back to the stage's
  index (`Balance.Stages[18]`) for any stage without a `level` of its own, which is every area past
  Mossy Glade. The portal's screen calls the same level "LEVEL 1" (its place on the portal). Now
  both name it the same way: `EndScreenRules.levelTab` (the level's own number, else its place on
  its portal, else the index for a stage on no portal), pinned by `tests/EndScreenRules.spec`.
- **REWARDS and BADGES beside a portal's level panel.** PLAY hid itself under a portal's screen
  (`PortalScreen.isOpen()` in `UI/LobbyHud`); the two buttons above it did not, and their edges
  showed past the panel's left side. Both now hide on the same test.
- **The health number, DASH and the skill bar under DEFEAT's panel.** The end screen draws over the
  run without a backdrop, and the three bottom bars stayed on, poking out under BACK TO LOBBY. They
  now go while an end screen is up (`UI/LobbyHud` `UNDER_END`, `UI/DashBar`) and come back when
  TRY AGAIN or NEXT LEVEL goes on.
- **REWARDS' count dot covered the word's S.** Moved to the button's corner.
- **The Dex's weapon grid showed different pictures from every other screen** (owner: "make sure the
  icons for everything in the gear ui, weapon and egg ui, and dexes all match"). Gear, the
  Blacksmith, the reveal and the Endless prize take `ShopAssets.weapons` (the 2D art) first; the
  Dex grid took `GearAssets.weapons` (the old mini pixel icons, 18 of the first two areas' weapons)
  first. It takes the 2D art now (`tests/DexBook.spec`).
- **Three pets' pictures were their models before the 2026-11-11 remakes** (#541): Thornwake, the
  Bramble Wilf and the Ember Wilf, all three from 2026-10-31. Cut again from the art each remake
  was built from, the Bogheart pets' way (`assets/ui/pets/remake_icons.py`) and uploaded. The Cave
  Cricket's was already its remake's reference.
- **A shut egg always said BEAT KING BLOBLIN**, so at launch the Bogheart Egg (waiting on the
  Drowned Village) would have named the wrong boss. `EggRules.lockWords` names the boss of the area
  it waits on, as a shut crate does (`tests/Eggs.spec`).
- **A Dex page said its rarity twice** ("COMMON." under the COMMON pill). The line under the pill
  no longer repeats it.
- **The new door arrow, turning upright over the plaque, read as a gold blob or was hidden.** The
  desktop camera stops with the gate's top half under the run HUD's bars, and from 68 degrees down
  an upright arrow shows only its top. It hangs low in front of the doorway, held still and leaned
  back 40 degrees so its stepped shape faces the camera (`Fx/DoorPointer`, `GoldPointer` `lean`).

Also measured, not changed (the owner's call, in TRACKER): on a desktop screen the bottom bars cover
the room's south 5 studs (ground z 23.9 to 29, the spawn at 23), and the top bars the gate's upper
part.

## A blue trail came out white on the lobby floor, and a flat one was a thin line (2026-11-13)

Seen in Studio Play before the trails shipped: Starfall, a deep-blue ribbon, drew as a white streak
on the lobby's cream stone, and every ribbon, laid flat on the ground, read as a thin line from the
lobby's low camera. **`LightEmission` 1 adds a colour to what is behind it**: blue added to near
white is white. The ribbon now lays its colour over the ground (`LightEmission` 0; a glowing one is
`LightInfluence` 0, lit by nothing but itself, so it still glows in a dark room), and a glowing
particle adds only 0.4 of its light. A brighter fin stands upright along the ribbon's middle
(`Trails.core.height`, 1.1 studs), which the low camera sees side on, and the ribbons are 1.4x as
wide. Measured in the next Play: the same ribbon read blue with its white cross stars on it. The
same holds for any Trail, Beam or particle meant to keep its colour on a bright floor.

The star texture also failed its first load ("No asset content representation found") for some
minutes after `upload_image`: a fresh upload is still processing. It loaded later in the same Play.

---

## The picked class card swelled from its top-left corner over its neighbour (2026-11-13)

Seen 2026-11-12 on a wide screen: tapping a class card grew it to the right and down, over the edge
of the next card and the button under the row. **A `UIScale` grows a frame from its `AnchorPoint`**,
and the card's tile had the default (0, 0). The tile is anchored at its middle now
(`AnchorPoint` 0.5, 0.5 at `Position` 0.5, 0.5 in its holder), so it swells evenly on every side.
Anything else scaled for a press or a pick wants the same.

---

## A lone pet walked six studs from its player, off to one side (2026-11-13)

Owner: "MAKE THE PETS FOLLOW THE PLAYER CLOSER".

**The rows were always four pets wide.** `Fx/PetPreview` placed pet `i` in a column of a four-wide
row centred on the player, so one pet stood in the leftmost column, 4.2 studs to the side, and every
row stood 4 studs back: about 5.8 studs from the player. Now each row is centred on the pets
actually in it (a lone pet walks straight behind, two at 1.4 studs either side), and the first row is
2.5 studs back. `Combat/PetShots.HEEL`, where the server measures a pet's shots from, moved with it
to `(0, 0, 2.5)`. Each pet's own pace (`Config/PetGaits`) is unchanged, so a slow pet still trails
while the player runs.

## The story's ding rang two seconds after King Bloblin's eyes went small (2026-11-12)

Owner: "make sure the cutscene for bloblin plays the ding effect when his eyes get small and his
eyebrow raises", then "the ding in the cutscene is already good, it just doesnt match the visual".

**The ding is in the music, and the music is one uploaded track.** `story_theme.py` scored it to
the frames' holds as they were on 2026-10-25, with a bell 0.8 s into the Eyes shot, where the second
picture (small pupils, the raised eyebrow, the yellow marks) comes in. On 2026-11-06 two pictures
were cut and the two Steam pictures held longer (#495), and the music was not rendered again. Every
shot from the Lounge on then came in early: 1.3 s by the yawn, 1.9 s from the Bushes to Steam, 0.3 s
from Crumple to the end. Measured in the shipped file, the ding rings at 22.7 s; the small eyes came
in at 20.8 s. (Not the animation of 2026-11-10: it draws each frame for its hold, as the still
cutscene did.)

**Fixed in the holds, not in the track** (the owner wanted no new upload). `Config/Story`: the two
shots that lost a picture hold their one picture for the whole of their time (Chest f02d 1.3 to
2.6 s, Yawn f04a 1.2 to 1.8 s), which puts everything up to Steam back on its cue and the small eyes
at 22.7 s; Steam keeps the owner's 2.0 s a picture; and Crumple, Rise and Breath, where the music
only holds its strings, run 3.5 s together instead of 5.1 s, so the roar is on its swell again. The
chest bump moves with its picture (Rise, 0.8 to 0.5 s). The story is 0.3 s longer.

**Kept by a spec.** `Music.story.cues` is when the uploaded track lands each shot and
`Music.story.ding` its ding; `tests/StoryTimeline.spec` fails, naming the shot, if a shot comes in
more than 0.05 s off its cue or the Eyes shot's second picture off the ding. All nineteen cued shots
are now within 0.0 s. A new render of the music, uploaded, brings new numbers there.

## A station's `[E]` prompt was a harsher colour than the kit's; the loading tip was 8 points tall on a phone (2026-11-12)

Found while putting the UI in Lagoon (`Config/UiPalette`, `Util/UiContrast`). Two things that had been wrong before it:

**The old kit drew every piece in its colour squared.** `Kit.panel` set the frame's
`BackgroundColor3` to the colour *and* gave it a gradient of the same colour, and Roblox multiplies
the two. The station prompt (`GEAR [E]`, a `Kit.button`) asked for the palette's coral, (235, 102,
82), and drew (217, 41, 26): a hard red, under white words. The frame is white now and the gradient
alone carries the colour; the next capture shows the coral.

**The loading tip was written in a box sized for a wide screen.** On a phone held upright the
spotlight picture is 390 points wide, the tip's box was 33 points tall, and the longest tip (88
letters) came out at text size 8, two lines in 28 points. The box is 116 picture pixels tall there
now (60 on a wide picture), on its white plate (`Util/TipPlate`): the same tip is three lines in 51
points, about size 14, and the plate ends 5 pixels above the foot of the lowest-barred picture.
Measured in a 390 x 844 frame in Studio, not on a phone.

Also from the same look: DEFEAT's TRY AGAIN is dark words on the sunny button, and the dark outline
every end-screen word carries smeared them, so that one line has none (`EndScreenTheme`
`defeat.text.buttonStroke`).

---

## The daily REWARDS screen opened over the tutorial's first room after SKIP (2026-11-12)

First-five-minutes playtest, BUG 1: pressing SKIP on the story put the login calendar on top of
tutorial room 1 and its NEW ENEMY! card, and spent the day's one automatic opening there.
`UI/RewardsScreen`'s loop called the player "in the lobby" when `InLobby` was true and no cutscene
gui was up, and that is also true in the moment between the story's end and the tutorial starting:
0.1 s in Studio (story gone at 35.9 s, stage 6 at 36.0 s), against a loop that looks every 0.5 s, so
about one SKIP in five; on a live server it lasts as long as the teleport. `InLobby` cannot say
"this player stands in the lobby", so the server now says it: the Player attribute `Arrived`
(`RunSession.ARRIVED`), set at the title's end only once the tutorial is ruled out, on a join that
skips the title, and by `RoomController.toLobby` after a run (never on a run server, whose lobby
only stands in until the teleport). The automatic opening waits for it, and a station screen opened
from a button closes if a run starts under it (`UI/StationScreen`). Measured in Studio: through
title, SKIP, the tutorial and Victory `Arrived` stayed unset and REWARDS shut; it was set as the
lobby came up at 218.4 s, and REWARDS opened by itself 0.4 s after class select closed; left open
when a run started, it was gone 0.1 s later. Anything else that must wait for the lobby should read
`Arrived`, not `InLobby` alone (the class screen still gets by on a 2 s delay).

## The tutorial's LEVEL UP! prompt sat on the first draft's heading and card tops; a dead REROLL was drawn (2026-11-12)

Same playtest (B6 and section 4). `UI/TutorialPrompts` hung its card prompt at 1.2% down the
screen, whatever the draft did: at 2091 x 1113 it covered y 13 to 220, the draft's LEVEL UP! and
subtitle whole (82 to 162) and the crowns of all three cards, and a picked card rose 28 pixels
further under it. Under the hand a grey REROLL was drawn although the tutorial's hands are fixed
and have no redeal. Now the prompt stands in for the heading: `DraftScreen.setHeading` puts the
panel's own heading away (never the same words twice) and `RunHudRules.draftUnder` moves the panel
down, shrinking it only if it must, until the cards' room (crowns, and a picked card's rise) starts
under the prompt, which follows the panel (`DraftScreen.headingLine`). REROLL is drawn only when
the hand has a redeal to give (`RunHudRules.draftReroll`: not the tutorial, not an Angel, not a run
that has spent them; the gamepad strip's X goes with it) and CHOOSE! is centred without it.
Measured at 2091 x 1113: panel at 0.93 with the prompt ending 7 pixels over the cards' room, card
tops 121 pixels under it, REROLL hidden, CHOOSE! centred on 1044.5 of 2091; the next tutorial hand
(no prompt) had its heading back and the panel exactly where it was before, 986 x 898 at scale 1.
`tests/RunHud.spec` holds both rules, with phone sizes; no phone has been looked at. On a short
computer screen (768 high) the first hand's cards come out at about three quarters of their usual
size while the prompt is up.

## VICTORY showed "CHEST x0", and NEXT LEVEL after the tutorial went to the lobby (2026-11-12)

Same playtest, B8. The tutorial pays coins and no chest, egg or item, and Victory's chest slot drew
the area's chest dimmed at x0, which reads as "you got nothing"; its button said NEXT LEVEL and
went to the lobby and class select, as the tutorial is meant to (`RoomController.requestRestart`).
`Util/EndScreenRules` decides both now: the chest row is built only when the run paid a chest, a
first clear's egg or a boss's item (otherwise the coins and gems move to the middle of the box),
and the tutorial's Victory says CONTINUE (`EndScreenTheme.victory.lobbyText`). Seen in Studio: no
row, the two slots centred in the REWARDS box, CONTINUE into the lobby. `tests/EndScreenRules.spec`.
BACK TO LOBBY is still under it there and does the same thing.

## A duplicate weapon said "+1 COPY" and nothing was saved; the 40% refund was never paid

The 2026-11-11 loop and UI review, item 1. A crate that rolled a weapon
already owned showed "+1 COPY" and kept nothing: `Wallet.grantWeapon` set
`weapons[name] = true` again, and the 40% back that CLAUDE.md promised was
config and a function (`Shop.duplicateRefund`, `ShopRules.refund`) that
nothing called. The owner's merge (2026-10-28) had been built on a branch
that never reached main. It is in now, as save version 10: every copy is
kept at tier C (`profile.tiers`), three of a tier make one of the next, C to
B to A to S, and the best tier held scales the damage (`Util/MergeRules`,
MERGE on the gear screen's item card). Measured in Studio, 2026-11-12:
twelve Mossy Glade crates left the Acorn Bow at C 10 in the save (and the
reveal's note reads "+1 C COPY TO MERGE"); MERGE on its card made it C 7,
B 1 and its tile "B x8"; merged to A and equipped, the ATK plate went from
100 to 151 and the server's hits on a training dummy from 100.00 (Twig Bow,
C) to 151.20 (the bow's own 1.05 times A's 1.44). A Mosslet merged to B hit
for 38.40 against its 32. Five bad requests to the remote (a tier with fewer
than three, a weapon not owned, a wrong kind or type) changed nothing, and
two sent at once merged once. Words on a reveal that promise something kept
must be checked against what the save holds afterwards.

## Run banner said "You died - restarting"; the leave panel said progress is lost

The 2026-11-11 loop and UI review. Nothing restarts by itself after a death:
the Defeat screen offers the retry. And leaving a run keeps the coins its
kills paid, which are in the wallet the moment they are earned
(`RunSession.payCoins`); what ends is the run. The banner now says DEFEATED
(`Util/RunHudRules.status`, pinned by `tests/RunHud.spec`) and the panel
"You keep your coins. The run ends here." (`UI/ControlMenu`). Words on a
screen that describe what the server does must be checked against the server.

## Phone: MENU under the moving thumb, draft buttons 27 points tall

The 2026-11-11 review, on an upright 390 x 844 phone. The MENU button stood
136 x 64 at the left edge at mid-height, where the left thumb moves, and its
confirm panel, laid on the 1920 x 1080 sheet, came to about 142 points wide.
The draft is fitted to the screen's width, about half size, which left
Choose! and Reroll some 87 x 27 points over an empty lower half. Now the MENU
is a 48-point pause icon at the top left with a panel sized in points, and
the upright draft has a tray under it with 56-point buttons and the selected
card read out (`Util/RunHudRules`, `Config/Hud`). Anything a thumb presses is
sized in screen points and checked at 390 wide, not placed on a 16:9 sheet.

## Howl Aura arrows invisible from above

Owner, 2026-11-10, on the review sheet: the pet Howl Aura's arrow could not be
seen in game. Its two chevrons (`FxPetHowlAura`) stood upright, drawn in the
GLB's XY plane and 0.42 thick, so the top-down camera saw only their edge.
Fixed by a 90 degree turn about X on the `Chevron1` and `Chevron2` nodes of
`assets/models/effects/fx_pet_howl_aura.glb` (and its source), which lays the
">" flat; their clips move only translation and scale along X, so the outward
pulse is unchanged. Re-imported; `ModelClips` and `ImportedModels` regenerated.
An effect meant to be read from above must lie in the ground plane.

## Tutorial prompts hard to read

Owner, 2026-11-07: "i need to make it easier for the player to see everything
that the tutorial is saying, i want the text to be in the same text as the ui
now". The prompts were dark Arcade-font boxes of fixed height with
`TextScaled`, so the long level-up text shrank to fit (smallest on a phone);
the move prompt went after 8 studs, about half a second of walking; and the
panel tied the skill bar on DisplayOrder 101. Now `UI/TutorialPrompts` draws
the chunky UI's blue panel (`UI/Chunky` colours, Fredoka One, gold title,
white words with a navy stroke) that grows to fit words sized from the screen
(body 20-36 px, title 26-50 px), on DisplayOrder 102, and the move and dash
prompts stay at least `Tutorial.minShow` (3 s), the shooting one 7 s.
Measured in Play at 2333 x 1153: level-up panel 1000 x 202 with body 36 px
(`TextFits` true); at phone width (367 px wide) it is 170 px tall.

---

## Holes in the player bodies (Ranger Female)

*Moot since 2026-11-07: the owner had the class bodies removed after the capped
bodies showed streaks ("this looks terrible", "get rid of the class models
entirely").*

Owner, 2026-11-07: "there are holes in the female ranger when i selected her".
`split_r15.py` cut each Tripo body into R15 parts but left every cut open, so
a bent knee, turned head or swung arm showed the inside of the shell. Thin
hoods and capes were one-sided. A first cap pass barely helped: glTF splits
vertices along UV seams, so every seam read as a hole and `holes_fill` gave up
on the real cuts tangled with them. Now `close_up` welds the seams first, fills
with `holes_fill`, fans a cap over any loop it skips, and gives accessories
back faces. Measured in Blender, Ranger Female's open edge on her body parts went
from about 7 m (1,420 edges) to 0.6 m, most of it under the hood; the other 7
bodies dropped the same way. Bodies are now about 9,700 to 11,200 tris.

## The lobby camera could swing under the floor

**Seen:** pitching Roblox's own lobby camera up swung it below the courtyard, showing the underside of
the floor and scenery. **Cause:** the lobby's floor and scenery are built with CanQuery off, so the
default camera's occlusion never sees them. **Fix:** `TopDownCamera`'s floor guard, bound straight
after Roblox's camera in the lobby, slides the camera in along its line to the player until it is 1.5
studs above the ground the player last stood on. **Measured:** in Play, a camera forced 8 studs under
the floor every frame ended 1.5 above it on all 15 frames.

## The lobby's sky was grey and its front buildings faced away

**Seen:** the lobby from above under a grey sky, the Your Gear and Dexes buildings and both
leaderboards showing their backs to the camera, the trees towards the sun glowing white.
**Cause:** `Config/Lobby.light`'s warm haze (density 0.22, haze 0.9, glare 0.1) at clock 8 greyed
the whole sky; every building faced the fountain, so the southern two faced north, away from the
camera, and the boards had been turned to read north. **Fix:** a thin blue haze with no glare at
clock 9.5; buildings face south turned 0.25 rad in, the boards read south. **Measured:** in Play from
the sheet's angle, the sky reads blue with clouds and all four doors and both board faces are in view.

## The Warden's swing on screen was not the blow that landed

**Symptom**: 2026-11-11 playtest, measured at King Bloblin: 13 swings played on screen with no server swing (nothing hit), 12 server swings landed with no swing on screen, and from the first of them on the client's combo ran a blow ahead -- a side swipe drawn over the server's slam, and the reverse.

**Cause**: a swing the server started in the frame or two after the player began moving (before the server saw it) was called off at its Hit marker, but kept its booked cooldown, while the client had never swung; the server's next swing came a cooldown after the phantom, the client's on time. And when the two decided a cancel differently (the client's blade past its marker just before the move), the client's combo place drifted for the rest of the run.

**Fix**: a cancelled swing gives its cooldown back on both sides (`MeleeSystem`, `LocalFiring.cancelSwing` from `WeaponPose`), and the server publishes its settled combo place as `Combo`; `WeaponPose` takes each melee blow from it.

**Measured**: Warden, 1-10 rooms 1-2 and King Bloblin: 1 client-only swing and 0 server-only landed swings of 96 (was 13 / 12 of 90); the blow drawn matched the blow landed on 81 of 82 (was about half).

## The first player into a new server fell through the world at join

**Symptom**: 2026-11-11 playtest: on every Play the character dropped from the arena's spawn pad to y -480 before the lobby caught it, 20 studs short of the height Roblox destroys a fallen body at.

**Cause**: the server loads its meshes and builds the lobby before it handles players; a body that spawned meanwhile sat on the arena's non-colliding spawn pad over nothing and fell until `onCharacterAdded` ran.

**Fix**: from the moment the spawn pad exists until players are handled, `Main.server` anchors every new body where it spawned, then puts it in the lobby and lets it go.

**Measured**: Studio Play, autopilot watching the root: no position below y -3 at join (before: -24 to -480 on every Play).

## After a room started, the damage landed before the arrow did

**Symptom**: 2026-11-11 playtest, measured: at most room starts the Ranger's drawn arrows went 0.05-0.2 s after the server's volleys and stayed that far behind for the whole stand, so each enemy flashed and took its hit before the arrow reached it.

**Cause**: the server sees a room's enemies become targetable a frame or two before the client does, so it fires first; the client's aim cache also reused a "nothing in line" answer for 80 ms. Both sides then kept their own cadence, so the first shot's lag lasted the stand. And the server's copy of the player's own volley was always thrown away, so a volley the client had not drawn was never drawn at all.

**Fix**: `LocalFiring.serverVolley` matches each server copy to a volley the client drew in the last second; a copy with no match is drawn from the server's copy and re-bases the client's rhythm on it. The aim cache keeps only answers that found a target.

**Measured**: Ranger, 1-4, 172 server volleys: 168 drawn within 0.05 s of them (before: 24 of 122), none drawn twice, none early.

## Sword blows (and arrows) landed with no attack on screen while hasted

**Symptom**: 2026-11-11 playtest, measured: a Warden with Battle Cry stacks and the Ember Wilf's howl took damage-dealing swings the client never played — the server swung 53 times, the client 42; damage landed with no swing, and the blade arrived after the damage on the hasted swings it did play.

**Cause**: the server divides the cooldown by the pet's howl and Battle Cry's stacks (`Combat/FiringSystem`), but neither reached the client: `LocalFiring` predicted on the unhasted cooldown, and `WeaponPose` timed every clip to the base cooldown even under Momentum, while `MeleeSystem` lands the blow at the Hit marker of the clip played at the hasted speed.

**Fix**: the server publishes its haste as the player's `AttackHaste` attribute; `LocalFiring` divides by it, and passes each attack's cooldown to `WeaponPose.release`, which plays that attack's clip at the speed the server times its blow by.

**Measured**: Warden, 1-3, Battle Cry + Ember Wilf: server 78 swings, client 73 (was 53 / 42), every paired swing on the same cooldown across 18 distinct hasted cooldowns, blade within 0.1 s of its damage on 65 of 69.

## Two quick shots right after stopping (double shot, fire rate above the weapon's)

**Symptom**: 2026-11-11 playtest, measured: right after the player stops (or a target comes into line), the next volley goes far sooner than the cooldown — staff volleys 0.1-0.67 s apart on its 1.4 s cooldown, a bow volley 0.4 s after the last on 0.7 s. The two sides then sat out of step for the whole stand (the drawn orb 0.48 s ahead of its damage for 20 s).

**Cause**: `FireRhythm.fired` booked a volley at its due time unless it was a whole cooldown late. Any volley that waited for something real — the settle after a move, a target in line — but less than a whole cooldown was booked as if it had gone on time, so the wait was banked and the next volley came that much sooner. Each side banks or restarts on its own lateness, so when one banked and the other restarted, they held an offset of up to a cooldown.

**Fix**: only a frame's rounding is carried: a volley more than `FireRhythm.CARRY` (0.1 s, one frame at 10 fps) late starts the cadence again from now. `tests/FireRhythm.spec` pins that a late volley banks no more than that, and that stop-start never puts two volleys inside one cooldown.

**Measured**: Ranger, 1-2, 115 standing gaps after the fix: 0 shorter than the cooldown (before: 1 in 81 bow, 7 in 47 staff).

## The enemy took the damage after the arrow had flown past it

**Symptom**: 2026-11-03, the owner: "the enemy does take damage, but the arrow has already flown past, or the spark is in the wrong place."

**Cause**: the firing rhythm drifted. Player fire is predicted, not request/response: the server (`Combat/FiringSystem`) and the client (`Combat/LocalFiring`) each run the same rule on their own clock and each spawn their own volley. Both booked a volley with `lastFiredAt = now` — the frame it actually went out on. A volley can only go on a frame boundary, so it is always a little late, and booking it at `now` carried that lateness into the next interval instead of spending it. The error compounded, for as long as the player stood still, and the two sides round by different amounts: at 0.7 s cooldown the client at 15 fps books `ceil(0.7 / 0.0667) × 0.0667 = 0.727 s` a volley (+27 ms) while the server's 60 Hz Heartbeat books 0.7014 s (+1.4 ms). Nothing ever pulled them back into step. Whichever side was behind applied its damage nowhere near its own arrow — which is both halves of what the owner saw. The hand-over suspected the replicated character root lagging the client's own; it is not that (and it cannot be measured in Studio Play, where the two share one DataModel: the drawn arrow sits 0.42 studs off the server's line there, and no more).

**Fix**: `FireRhythm.fired(state, now, cooldown)`, used by `FiringSystem`, `MeleeSystem` and `LocalFiring` in place of writing `lastFiredAt` themselves. It books the volley at the time it was *due* (`lastFiredAt + cooldown`), so each one is at most one frame late and the lateness is not inherited. A rhythm more than a whole interval late — nothing asked it to fire for a while — starts over from `now` rather than banking a backlog into a burst. `tests/FireRhythm.spec` now steps a server rhythm at 60 fps and a client rhythm at 15 fps over 30 s of standing still and holds both within one client frame of their due times and of each other; the old booking fails it, and the old spec never could, because its helper set `lastFiredAt = now` itself and only ever checked the first shot.

**Measured**: in Studio Play, standing still, arrow speed 82.5 studs/s, client 15 fps and server 60 Hz, each drawn arrow paired to its own volley by perpendicular distance to that volley's ray. Five consecutive volleys ran -119, -151, -168, -201, -219 ms apart (server firing first), and the drawn arrow sat 9.7, 12.5, 13.8, 16.6 and 17.9 studs behind the server's — a pure time offset, growing about 25 ms a volley without bound. Over 30 s of standing still the old booking drifts 1333 ms from the due time and leaves the two sides 716 ms apart (59 studs of arrow, the width of the room) and firing a different number of volleys, 42 against 41; the new one holds both inside one client frame, 66 ms, and both fire 43.

**Left alone, measured**: the damage number is drawn at `enemy.position`, 2.8-3.1 studs from the contact point the server reports (8 of 8 hits) — a number over the body is the genre's convention, so it is the owner's call rather than this fix's.

## The lobby's Gear Station almost overlapped the Blacksmith

**Symptom**: 2026-10-26, the owner after a playtest: "gear area needs to be moved because it almost overlaps with the blacksmith area."

**Cause**: when the lobby was doubled (`scale` 6), the stations kept their places from the sheet, but each piece's footprint grew to 36 × 24 studs. The Gear Station at (74, 0) and the Blacksmith at (60, −28) ended up 3.9 studs apart, with the smith's seat between them. Nothing checked the spacing.

**Fix**: the Gear Station moved out east and south to (86, 6), and the Dex Hall and its lecterns 8 studs further south to make room (`Config/Lobby.stations`). `Lobby.spec` now keeps every station's footprint at least 6 studs from every other's, measured on X or Z.

**Measured**: in Studio, from the built meshes' boxes: Gear Station to Blacksmith 9.9 studs (was 3.9), to the smith's seat 9.4, to the Dex Hall 13.1.

---

## Stumpy's Root Snare did not hold anything

**Symptom**: 2026-10-26, the owner after a playtest: "stumpy needs to hold enemies in place."

**Cause**: the root was a slow to 0 (`EnemyManager.slow(model, 0, …)`), and a slow only scales the walking speed. Everything else an enemy does to move went on: an Ember Wilf's lunge travelled at full speed, a burrower dived, and every hit's knockback slid it (the stagger skips walking, not sliding). It lasted 1 s every 4 s, and the roots were drawn by the client under whichever enemy was nearest the *pet* for a fixed 1.6 s, not under the one the server held, which is nearest the *owner*.

**Fix**: a root is its own hold (`EnemyManager.root`, `rootedUntil`; timing in `Shared/Util/RootHold`): while held, `stepEnemy` zeroes the knockback, does not dive, walks at 0, and `stepLunge` starts no lunge and ends one under way where it stands. And `separate()` no longer shoves a held body: the first Studio run with all that in still had a held Wilf drifting 3.9 studs in 2.9 s, pushed along by the enemies walking into it, so the other body now takes the whole push. It still attacks from where it stands. The server publishes `RootedUntil` (server time) and `RootedBy`; `Fx/RootHoldFx` draws the pet's `Hold` piece (`Config/PetAttacks`, kind `Hold`) on that enemy, its clip stretched over the hold. 1.75 s every 4 s; bosses are not held (`root.boss = 0`: their moves are timelines). `tests/RootHold.spec` pins the timing and that a hold stays under half the time.

**Measured**: in Studio, Mossy Glade room 3, Stumpy at heel, three Wilfs and a Charger chasing a player walking a circle: a root every 4.0 s holding 1.71-1.73 s; held enemies moved 0.000 studs over 6.0 enemy-seconds (free ones about 4 studs a second); the snare drawn under the held enemy in 361 of 361 samples. Before the `separate()` change, a held Wilf moved 3.86 studs over 2.9 s.

---

## Shop weapons leant every which way; Diagonal Arrows' icon fired backwards

**Symptom**: 2026-10-26, the owner after a playtest: "change icons in shop to all be at the same angle. change diagonal arrow icon to only the top 2 since there are no arrows fired behind the player."

**Cause**: each shop weapon is the three-quarter view cut from its own reference sheet, and the sheets draw it at whatever lean they liked (measured: −19° to +32°, bows facing either way). Diagonal Arrows' Glow Toy icon (and Diagonal Orbs') is an X of four, but the cards only ever fire forward (±30°, `AbilityEffects`).

**Fix**: `three_quarter.py` levels every cut-out (`level`): a bow is mirrored so its belly is left and its string right, then each weapon is turned until its long axis leans 21.3° right, the Acorn Bow's (its old Codex icon kept as it was). Codex redrew both diagonal icons as a V of two forward shots (`assets/concepts/blocky/ui/cards/`), put on the Rare tile by `glow_toy_cards/compose_icon.py`.

**Measured**: all 17 re-cut weapons' long axes at 21.3°; the 19 new images load in Play (`PreloadAsync`, 19/19 Success).

---

## The story cutscene's sound did not match its picture on a phone

**Symptom**: 2026-10-26, the owner on a phone: "the bloblin cutscene audio did not match where the clip was at visually on the phone".

**Cause**: the picture ran on its own clock (`os.clock` from the start) and the music was started once beside it. A phone that started the track late, or stalled it while streaming, left the music behind the frames for the rest of the cutscene; nothing ever brought them back together.

**Fix**: `StoryCutscene`'s clock follows the music: while it plays, any drift over 0.15 s (`DRIFT`) puts the clock back on `Sound.TimePosition`, so the frames wait for late music. A track not loaded when the clock starts joins at the clock's position once it is. The same change added portrait frames for phones held upright (`Config/Story.portraits`).

**Measured**: in Studio, 2,503 render frames across the cutscene: the picture's time within 0.022 s of the music's position throughout, all 40 frames in order, no gaps.

---

## After picking an upgrade, the first hit landed before its attack animation

**Symptom**: 2026-10-26, the owner after a playtest: "fix the attacking after an upgrade is selected, the projectile hits before the animation of attacking plays".

**Cause**: the server skips its whole step while a card screen (or a banner, or a NEW ENEMY! screen) is up, but `os.clock()` keeps going and the session's `stationarySince` and `lastFiredAt` stayed where they were. On its first frame back the server found a long settle and an expired cooldown and fired at once. The client's prediction starts its rhythm over on resume, so it drew nothing for a whole cooldown, and it skips the server's copy of its own volley: damage landed with no arrow and no attack on screen, and the client's own shot and animation came 0.7 s later. A melee swing begun before the pause landed the same way. Separately, the NEW ENEMY! screen sent GOT IT! to the server at the click but cleared the client's pause only once the sheet had swept away (`NewEnemies.leave`, 0.4 s), so even with both rhythms reset the server's arrows led the client's by about 0.35 s.

**Fix**: `Shared/Combat/FireRhythm`, the move-or-shoot rhythm both sides keep (`settle`, `resume`). The server's first step after any hold calls `RunSession.resumeAttacks` (and `MeleeSystem.resume`, so a swing still in the air never lands and gives its combo place back); the client's `RunPaused` resume does the same in `LocalFiring`. `WeaponPose` holds still behind the screen and starts the weapon from Hold on resume, so the draw plays before the release. The NEW ENEMY! screen lets the client go at GOT IT!, the same moment the server does. `tests/FireRhythm.spec` pins a full settle and cooldown after any pause and the two rhythms firing on the same frame.

**Measured**: in Studio, a level-up hand picked with three Tanks alive: the hand closed at 230.793 s, the server's first shot came at 231.524 s (one cooldown later) and the client drew its three arrows at 231.526 s, on the same frame. After a NEW ENEMY! screen, before the screen fix: server shot 30.499 s, client arrow 30.867 s (0.37 s behind, on every shot after). After it: client 28.432 s, server 28.464 s. A Warden blow picked mid-fight landed after the pick, not on it.

---

## The XP bar rose before the crystals reached the player

**Symptom**: 2026-10-26, the owner: "make sure the xp bar goes up when the crystals are collected, not when dropped".

**Cause**: the server credited a crystal's XP the moment it was taken, which is when its flight to the player *starts* (`collectFlight`, 0.45 s). And a crystal could be taken while still popping out of its kill: with a 7-stud magnet and 2.2 studs of scatter, a kill near the player was "collected" on the frame it dropped, so the bar (and any level-up hand) rose as the enemy died.

**Fix**: a crystal cannot be taken until it has landed (`Balance.Pickups.popTime`, shared with `Fx/PickupFx`), and its XP goes into `session.xpArriving` and is credited a flight later (`RunSession.landXp`, every frame the run moves). The tutorial's owed level-up is topped up with what is still flying in and lands with the last of it.

**Measured**: in Studio, a room clear: last crystals dropped 4.617 s, drawn in 4.916 s (`collectDelay`), XP bar moved 5.383 s (+0.467). A pick's room clear: taken 162.810 s, XP 163.261 s.

---

## The story cutscene kept cutting out and back in

**Symptom**: 2026-10-26, the owner on the run-through: "the king bloblin cutscene is not smooth, it keeps cutting out and back in".

**Cause**: every frame (two ImageLabel halves) was built hidden (`Visible = false`) and only shown on its turn. Roblox does not load an image it is not drawing, so each frame only started loading as it came on: it showed blank, and the cutscene's own "wait for a loading frame" held the clock and **paused the music** for up to 2 s, then let both go. `ContentProvider:PreloadAsync` during the title did not help: it downloads, but a label still has to draw once before it is ready. A fully transparent label (`ImageTransparency = 1`) does not load either.

**Fix**: `StoryCutscene.preload`, called as the title comes up, draws every frame's images in 2-pixel labels at 0.99 transparency on a screen of their own (`StoryWarm`), kept until the story ends. A frame becomes current only once its warm copies have loaded; until then the frame before it stays up, and on a cut the outgoing frame stays underneath until the new one's own halves report loaded. The clock and music never pause.

**Measured**: in Studio, 2,518 render frames sampled across the whole cutscene: all 40 frames in order, 0 black gaps between the opening and closing black, 0 music stops, the warm copies 80/80 loaded before BEGIN ADVENTURE was pressable (about 9 s into the title); before, 92 samples of a shown-but-unloaded frame in one run.

---

## Thornwood's enemies barely moved when hit (and their hit flash was faint)

**Symptom**: 2026-10-25, the owner: "the enemies in thornwood should be knocked back too". Then the rule for every enemy except bosses: "very briefly flash white on hit and get knocked back".

**Cause**: the server applied every enemy's `knockback` as a sliding shove (`EnemyManager.slide`), but the enemy kept stepping through it: walking at its `moveSpeed`, and for a Bramble Boar charging at 24 to 28 studs a second, which cancelled the push outright. Measured in Studio (client, hitbox along the line away from the player, 0.35 s after each hit): Bramble Boar hits moved it -0.83, +0.03 and +0.56 studs against a configured 2.5. And the flash: the Highlight's fill started at 0.35 (a faint wash), and the repaint to white only touches tinted parts. Imported Thornwood models are white meshes with vertex colours, so the repaint changed nothing on them.

**Fix**: `Balance.Knockback.stagger` (the slide's whole length, 0.25 s): after a hit an enemy only slides (`EnemyManager` `staggerUntil`, checked in `stepEnemy` before walking, lunges and attacks), then takes up where it was. Bosses take no knockback and step their own moves. The flash (`Fx/HitFeedback`) is now a solid white Highlight (`Feedback.hitFill = 0`) held for `hitFlashDuration`, faded over `hitFlashFade`, and switched off between flashes (Roblox draws only about 31 Highlights at once). `Balance.spec` pins stagger >= slideTime and every non-boss enemy's knockback > 0.

**Measured**: in Studio, Thornwood room 1, with the change swapped in: with a 0.15 s stagger, Bramble Boar hits moved +0.56, +0.87, +1.40 and -0.51 studs at 0.35 s, so the charge took back the rest. Hence the full slide length. The Highlight read fill 0.00 and on at 0.04 s, and off by 0.35 s, on every hit. With the 0.25 s stagger, the peak push in the 0.3 s after each hit was 1.89, 2.29, 2.31 and 2.35 studs (the slide alone reaches 2.37 of the 2.5).

---

## The Mossback Snail's shell did nothing you could see, on a timer

**Symptom**: 2026-10-25, the owner's Arcanist run-through: "mossback snail pet is not working how its supposed to". Its design (`docs/PETS-FOREST.md`, Attacks) is **Shell Guard**: *once per room its shell flies in front of you and blocks one hit*.

**Cause**: `Config/PetCombat` ran it like the shooting pets, on a 20 s clock: the shell came up 20 s after the pet joined and again every 20 s after a block, whatever the room, so the first 20 s of every run had no guard and a long room could have several. Its Attack clip (tuck into the shell, spin and leap forward, take a knock, hop back) played when the guard came up, behind the player with nothing to block; and when the shell did block, the server sent only `PlayerDodged "Guard"`, which `HitFeedback` draws nothing for (Steadfast's plates show their own guard), so the block itself was invisible.

**Fix**: a guard is no longer on the clock. `PetCombat.newRoom` raises every guarding pet's shell as each room (or fight wave) begins, called from `RoomController`; a guard pet joining mid-room comes in with its shell up. `RunSession.applyDamage` spends it on the first hit and fires `PetAttack`, so the snail plays its Attack *as it blocks*, and `Fx/PetPreview` flies a guarding pet 3 studs in front of the player, facing out, while that clip plays. `tests/PetGuard.spec` pins one block a room and a fresh one the next room.

**Measured**: in a Studio run (Ranger, the changed files swapped into Studio, the snail at heel, King Bloblin's room entered fresh twice): the first hit in the room came back `Guard` with no damage and `PetAttack` in the same frame; the snail went from its place at heel (-4.2, 4.0 studs from the player) to 3 studs in front (0, -3.0) by 0.38 s, held there through its Attack and walked back. The next two hits landed (39.2 each). Entering the room again blocked its first hit again. No `PetAttack` fired between blocks (none from a clock). Suite: 410 pass.

---

## The Glade Fox attacked from where it stood (its Leaf Dash never went anywhere)

**Symptom**: 2026-10-25, the owner's Arcanist run-through: "glade fox needs to actually dash to the enemies when it attacks". The fox played its Attack clip at heel, its slashes appeared on enemies across the room, and they took damage with the fox nowhere near them.

**Cause**: the pet only existed on the client, walking at heel. The server treated every pet as standing at its owner and landed the fox's three blows at once. The Attack clip's own lunge (2.7 GLB units forward between 0.17 s and 0.37 s, then back) was the only movement, a few studs on the spot.

**Fix**: a dashing pet (`Config/PetCombat` `dash`) runs a plan from `Shared/Util/PetDash`, shared by both sides. The server routes the fox to up to three enemies round the cover (`Enemies/Pathing`, at the fox's 0.8-stud radius), lands each blow as it arrives, and sends the plan with the attack. The client (`Fx/PetPreview`) draws the fox along the same plan, carried with each enemy as it moves. The Attack clip is posed to each run (lunge out over the run, slash held, lunge back over the run home), and the clip's own lunge is subtracted from the pivot so the fox is where the plan says. `tests/PetDash.spec` pins it.

**Measured** (Studio, sandbox dummies 30 studs apart, 32 dashes): each blow landed within 6 ms of its planned arrival, 2.6 studs from the enemy's centre (its half-width 1.5 + the fox's 0.8 + 0.3). The fox's body was within 0.15 studs of the landing at every hit, its head 2.5 studs from the enemy. It ran up to 50 studs out and was back at heel 2.2–2.6 s after it set off, inside the 3 s between attacks.

---

## Chain Lightning's animation never played (the Arcanist's chained orbs looked like arrows)

**Symptom**: 2026-10-25, the owner's Arcanist run-through: "chain lightning animation is not playing". The chain did its damage, but no zig-zag bolt, no spiked node and no crackle sound ever showed. The orb that jumped on was drawn as a plain player arrow.

**Cause**: two.
- The onward shot never said whose class it was. The server's chain and ricochet shots (`ProjectileSystem.fireOnward`) were announced with no `look`, so the client drew them in the `Player` (arrow) pool, not `PlayerOrb`. `ArcanistFx` only plays the bolt for a `PlayerOrb` that was chained, so it bailed out on every chain. The damage was never affected: the server's projectile is the same either way.
- Even with the look, the bolt went to the wrong enemy. `ArcanistFx` picked the nearest enemy ahead of the hit point without skipping the body the chain leaves. The orb meets an enemy at its near edge, so the enemy just hit was usually that nearest one. The bolt was then 3 to 4 studs long and ended at that enemy's own centre, hidden inside its body.

**Fix**:
- The projectile carries its class `look`. `FiringSystem` sets it, and `fireOnward` passes it on to the onward projectile and its `ShotFired` event, so a chained orb is drawn as an orb.
- `FxEvents.launched` now carries the body the shot leaves (`from: Model?`) in place of a `chained` boolean.
- The bolt runs from that body's centre to the enemy most nearly along the chain's aim (`chainTarget`). The server aims the chain straight at its target, so that is the one it jumps to. The cosine to beat is `Balance.UpgradeFx.boltAimed`, and the reach is the ricochet's plus `boltReachSlack`.

**Measured**: Studio, Arcanist with Chain Lightning 2, sandbox dummies plus Melee Chargers. Before: 4 of 4 onward shots arrived with no look and were drawn as arrows. With the look fixed but not the target, bolts were 2.7 to 3.6 studs long, ending on the hit enemy's own centre. After: 13 of 13 chained orbs drew a bolt, 3.4 to 14.7 studs long, each starting 0.00 studs from the hit enemy's centre and ending 0.00 from another enemy's centre (a probe inside `ArcanistFx`). A capture shows the bolt between two enemies.

**Watch for**: a shot the server invents (chain, ricochet, anything new through `fireOnward`) has to carry everything the client draws it by. The client's own volleys get `look` from `LocalFiring`, so this only shows on server-invented shots.

---

## Pet damage landed before the pet's projectile got there

**Symptom**: 2026-10-25, the owner's Arcanist run of the Mossy Glade: "hootmoss damage happens instantly instead of happening when the projectiles actually hit the enemies", and the Babacorn the same. The damage numbers popped on the enemy while the feathers and acorn pellets were still drawn flying toward it.

**Cause**: `Combat/PetCombat` landed every blow of an attack at once, when the pet's first piece left (`Config/PetAttacks` `at`), while `Fx/PetAttackFx` flew each piece for distance / `speed` seconds after that, and the Babacorn's second and third pellets left 0.2 s and 0.4 s later still. The server never knew a projectile was flying.

**Fix**: `Shared/Combat/PetShots` holds the one clock both sides use: blow n rides piece ((n - 1) % count) + 1 of the pet's first piece, which leaves `at + (piece - 1) * every` into the attack and flies `max(0.15, distance / speed)`. `PetCombat` schedules each blow for when its piece leaves, measures the distance then from where the pet stands (`PetShots.heel`, at heel of the owner as `Fx/PetPreview` places it), and lands it a flight later; `PetAttackFx` takes its flight time from the same function. A target that moves is followed (the Hootmoss's feathers home on it, and the blow lands on it wherever it is); one that dies on the way loses the blow, which is not passed on. A pet whose first piece is not a projectile (tongue, beam, snare) lands at once as before. `tests/PetShots.spec` pins it.

**Measured**: in a Studio run (Arcanist, sandbox dummies 56-58 studs off, the changed files swapped into Studio), from the server's `PetAttack` on the client: the **Babacorn**'s pellets left at 0.10 / 0.30 / 0.50 s and their pieces ended at 1.77 / 1.97 / 2.17 s (56 studs at 34 studs/s = 1.65 s); its three damage numbers came at 1.80 / 2.00 / 2.20 s, 15-67 ms after each landing, over three attacks. The **Hootmoss**'s feathers left at 0.25 / 0.40 / 0.55 s and ended at 2.33 / 2.47 / 2.67 s; its hits came at 2.40 / 2.50 / 2.60 s. Before, every blow landed at the first piece's `at` (0.10 s and 0.25 s), with the projectiles barely out. The server's heel point read within 0.1 studs of the drawn pet's distance to each dummy. Suite: 403 pass.

Not fixed here: the client aims every Hootmoss feather at the nearest enemy, while the server hits up to four, so its second to fourth targets take a feather's blow on the feather's clock with no feather drawn going to them (it was so before, only instantly).

---

## A model's lit or flash pieces came out as `nan`, or the converter crashed

**Symptom**: 2026-10-24, bringing the 44 upgrade-effect GLBs in. `imports_to_luau.py` stopped at `FxMomentum` with `numpy.linalg.LinAlgError: Singular matrix`. Once past that, Selene reported 152 errors, all `` `nan` is not defined ``, in the generated `Config/ModelClips/FxMomentum`, `FxPrecision` and `FxStrength`. Every one was a part's rest `cframe` with a valid position and four `nan`s for its rotation: `Seg_00_Lit`, `Ring_Lit_Seg01`, `ArmBandLeft_GripFlash`. In game, a NaN rotation is a part that never appears.

**Cause**: those pieces rest at **zero scale** — the lit and flash states of an effect, shrunk to nothing until a clip grows them. Both tools recover a node's turn by dividing its world matrix by its axis lengths, and with a zero length that is a division by zero. It happened in three places: `glb_clips_to_luau.local_trs` (a node given as a matrix), the part rest pose in `glb_clips_to_luau.convert`, and the rigged-import turn in `imports_to_luau.primitives` (`np.linalg.inv` of a singular matrix). Pets and King Bloblin never hit it: nothing of theirs rests at zero scale, so a fallback taken only in that case cannot change them.

**Fix**: each of the three now checks for a zero-length axis first. When it finds one, the turn comes from the surviving axes (`rebuilt_turn`, each missing axis the cross product of the next two) or from the chain of node rotations alone (`turn_of`, `turn_only`), which a zero scale cannot break. Otherwise the old code runs unchanged.

**Measured**: 0 `nan` across all 88 generated `Fx*` modules (was 152). All four gates clean. After StyLua, every existing `PetModels`, `ImportedModels` and `ModelClips` module was byte-identical to `main` (0 files changed), so the fallback touched nothing that worked before.
## The playtest lagged badly after a big import

**Symptom**: 2026-10-24, owner: "the playtest is lagging a lot now", right after importing the 44 upgrade effects. Measured over 4 s of a fresh playtest: **26 FPS**, 38.7 ms average frame, 133.6 ms at the 95th percentile, a 323 ms worst frame. The client was drawing 4,826 parts.

**Cause**: every Studio import lands in the Workspace and stays there. 65 of them had piled up — pets, King Bloblin, weapons and the 44 raw effects — **4,167 MeshParts**, Heavy Blade alone 771. The game never uses them (it builds every model from `Config`; no runtime code reads an import), but in the Workspace every playtest replicated and drew all of them.

**Fix**: moved all 65 into `ServerStorage.Imports`, which is neither replicated nor drawn. Both dump scripts (`tools/studio/dump_models.luau`, `dump_imports.luau`) now read there as well as the Workspace — without that, the next dump would find none of them, and `imports_to_luau.py` would prune the pets' and King Bloblin's modules for not being regenerated. `docs/PIPELINES.md` now says to move an import there as soon as it is dumped.

**Measured**: same playtest after the move: **60 FPS**, 16.7 ms average, 17.9 ms p95, 19.3 ms worst; the client draws 577 parts. Putting the imports back reproduced 26 FPS, so the move is the cause, not a coincidence.

---

## King Bloblin stood frozen, or held his lash fist on the floor

**Symptom**: 2026-10-24, Studio playtest of room 10 after #197.
- Some jumps to the room left King Bloblin playing no clips at all. All 72 of his parts were still welded to his hitbox, and the client logged `ModelAnimator: SlimeKing's parts do not line up with KingBloblin (fit error 0.499)`.
- On jumps where he did animate, a lash that grabbed went from Strike straight to Pull, never Hold, which `BossClips.spec` failed on.

**Cause**:
- His skin is welded to his anchored hitbox, and on a client a welded part lags the hitbox the server moves by a frame. `ModelAnimator` fit his rest pose from where the parts stood. When he replicated mid-jump, his eyes (the parts the fit reads) sat half a stud off, and the fit was refused.
- The grab is not a bug: the server resolves it as the slap begins, so a hit has no Hold.

**Fix**:
- `EnemyModel` gives every imported part a `RestCFrame` attribute, its exact place on the hitbox. `ModelAnimator` fits and rests from that.
- The spec now expects Strike → Pull on a hit.

**Measured**:
- Before: 1 jump in about 4 left him unanimated (`#197` in Studio).
- With him animated: 3 bounces then Winded, both lashes (Wind, Strike, Hold, Retract on a miss; Pull, ChestBump, Recover on a grab), every clip switching on its beat.
- The fist landed 0.3 studs short of a 9.4-stud lane, 0.2 off its centre line, 2.9 to 4.2 studs across, with all 24 link parts out. In the probe from the clip data, it landed at 5.5 to 6.0 on a 6-stud lane and 17.0 on an 18-stud lane.
- The `RestCFrame` fix (#198) is not yet seen in Studio, because the synced checkout is on another branch.

## Preview pets walked backwards

**Symptom** — 2026-10-23, Studio playtest of **P**: walking +X, every pet's
look vector pointed −X (−0.85 to −1.00 across the twelve).

**Cause** — `Fx/PetPreview` turned each pet half round more, assuming the
GLB's +Z front. `Config/PetModels` is written in the import's frame, where
the front is already the pivot's look vector (−Z).

**Fix** — no extra turn: `CFrame.lookAt` alone.

**Measured** — see the PR: walking +X, look vectors along +X.

## The pet preview showed two pets out of twelve

**Symptom** — 2026-10-23, first P press in a Studio playtest: the Slime
Prince and two thirds of the Mossback Snail followed the player; the server
logged "built 12 preview pets".

**Cause** — the client copied `ReplicatedStorage.PetPreview` as soon as
`WaitForChild` saw the folder. Twelve models of 1,000 parts replicate over
several frames, and the folder arrives before its contents.

**Fix** — the server stamps the folder with `Pets` and each model with
`Parts`; `Fx/PetPreview` waits (up to 20 s) until it holds them all.

**Measured** — a moment later the client held all 12, every part count
matching the server's (Glimmerhorn 262, Mossback Snail 137).

## Imported pets were grey, with flat leaves and mixed-up legs

**Symptom** — 2026-10-23, the owner's import of the twelve forest pets:
every part grey; the Mosslet's sprout leaves lying flat; Stumpy's four legs
all named `Leg_L_front`. The pet preview built from that dump would have
shown grey pets in the wrong pose, and the animator, which binds parts by
name, would have moved one leg four times or refused the model.

**Cause** — what Roblox's importer does to a Claude Design GLB: it drops
material colours; it names a mesh that several nodes share after the first
of them; and for a GLB with joint nodes it places each mesh as if no node
were turned (the turns go to its InitialPoses and Motor6Ds). The clip fit
also read the import's scale from part sizes, which a baked import reports
turned: the Fern Frog read 1.197 for a true 1.

**Fix** — `tools/imports_to_luau.py` trusts Studio only for mesh ids. It
matches each import to its GLB by part names and each part to its primitive
by place and size, then takes node names, colours and rest turns from the
GLB. `ModelClip.fit` reads scale from how far the parts spread;
`ModelAnimator` drives every part of a node.

**Measured** — all twelve pets matched to their GLBs within 0.001 studs.
Fitted against their clip data in Lune, every one came out at scale 1.000
(Hootmoss 0.999), turned half round, with error under 0.3% of its spread
(the Mosslet was 12% before multi-part names were left out of the fit).

## King Bloblin turned all white in a fight

**Symptom** — owner, 2026-10-24: "the king is all white". On the client, 60
of his 72 parts read pure white (1, 1, 1), his eyes alone amber; the server
had every colour right.

**Cause** — the hit flash (`Fx/HitFeedback`) paints a hit enemy white and
puts back the colour it saw when that flash began. A hit landing inside an
earlier flash saw the white and put that back. Enemies that die in a few
hits hid it, and the old round king was white by design (vertex colours);
the blocky King, hit faster than his flash lasts, stayed white.

**Fix** — each part's colour is kept from its first flash and put back
only when the last overlapping flash ends. A boss also skips the white-out
altogether and gets only a faint white wash (`Balance.Feedback.bossHitFill`):
under steady fire the flash and its Highlight never faded, so even with his
colours restored he still read pale.

**Measured** — see the PR: room 10, his parts in their colours throughout
a fight.

## King Bloblin's lash chain never appeared

**Symptom** — owner, 2026-10-24: "the lash attack is unfinished". Through a
whole lash (Wind, Strike, Hold, Retract) all 24 chain parts stayed at a
thousandth of a stud and never moved; his body animated fine.

**Cause** — `Fx/ModelAnimator` gathered the parts it drives once, when the
model was tagged. His 72 parts reach a client over several frames, and the
chain arrived after the tag, so it was never driven: unanchored, at its
tucked-away rest size.

**Fix** — any part of an animated model that arrives later joins the
animation (`DescendantAdded`).

**Measured** — see the PR: the chain's parts grow and fly down the lane on
the strike.

## The pond's edge was jagged

**Symptom** — owner, 2026-10-23: "fix the shadows of the pond, it should be
circular." Round the oval of water ran a dark, stair-stepped band.

**Cause** — two low-poly edges showed round a smooth ellipse. The water
sheet sat at y 0.03, under the lawn's lip, which shaded it in steps. And the
lawn mesh paints a darker green ring round the basin in triangles, out to
about 1.15× the pond's size (measured from the mesh's vertex colours:
98, 155, 50 against a lawn of about 140, 165, 95).

**Fix** — `placeModel` raises the water to y 0.1, clear of the lip, and lays
two smooth ellipses under it: a dark rim 1.08× the water, and the bank, in
the ring's own green (`ArenaPart.bank`), at 1.18×, covering the stepped ring.

**Measured** — in Studio, room 2: the stepped band is gone, and the edge is
two smooth concentric ellipses.

## The player walked across the pond, the thorns and the logs

**Symptom** — owner, 2026-10-23: "the player should not be able to walk over
any obstacles, including the logs and the pond."

**Cause** — each piece of cover's collision box is its own height (the pond
0.4 studs, the thorns 0.4, a stump 1.5, the log 2.8), so the boxes stop
arrows at the right height. But a Roblox character steps up onto anything
that low and walks across the top.

**Fix** — `Arena.build` puts a second, invisible wall over every obstacle,
`wallHeight` tall, in its own `PlayerWalls` folder. It has `CanCollide` on
and `CanQuery` off: it stops the character, and no raycast, sweep or
`GetPartBoundsInBox` sees it, so arrows still fly over low cover. Enemies are
kept out of cover analytically and never touch it either.
`tests/Arena.spec.luau` pins all three properties.

**Measured** — in room 2, driven into the pond at walking speed for 2 s, the
player stopped at z = 1.64 against the pond's edge at 0.68 (one body
half-width). Driven into a 1.4-stud stump, the player stopped 1.06 studs short
at floor height (y 3.89).

---

## The Slime King looked nothing like his model

**Symptom** — owner, 2026-10-23: "the king slime model looks nothing like
what it should. did you use the models that were imported."

**Cause** — the boss shipped with primitive stand-in parts (green ellipsoids
and a gold cylinder crown) "until the owner imports" the meshes. The owner
had already imported them, as model `slime_king_roblox` (83216994830889),
into the inventory rather than the place. A search of the place's tree found
nothing, and the inventory was never checked.

**Fix** — `EnemyDesigns.SlimeKing` now uses the imported meshes (Body,
Decor, Eyes, Arm_L, Arm_R), read from `InsertService:LoadAsset` of that
model: sizes and offsets ×2, mirrored for the importer's 180° turn, all white
so the vertex colours show (the eyes too: they are painted dark with amber
glints, not a glowing act colour).

**Next time** — before saying a model is not imported, list the owner's
inventory: `search_asset` with `assetType = "Mesh"` or `"Model"`, `scope =
"user"` and an empty query. Imports land there under the GLB's part names.

## The Arcanist's shots drew a beam across the room

**Symptom** — in a Studio capture, each Arcanist shot showed as a tiny dot at
the head of a cyan line about 60 studs long, reading as a laser rather than a
bolt.

**Cause** — the Arcanist's orb took the enemy orbs' trail, whose length is
set in seconds (0.6 s) because enemy orbs are slow. The Arcanist's shot flies
at about 100 studs/s, so 0.6 s of tail is about 60 studs. Separately, a
`SpecialMesh` pointed at the imported bolt mesh drew nothing at all, so only
the trail and the light showed.

**Fix** — the Arcanist's tail is a length, like an arrow's
(`PLAYER_ORB_TRAIL_STUDS`, 6 studs, turned into a lifetime from the shot's
speed). The bolt is loaded once on the client with
`AssetService:CreateMeshPartAsync` and cloned per shot, the way the server
loads every other mesh.

**Measured** — the shot is a `MeshPart` in flight, and a game-view capture
shows a bolt with a short comet tail.

---

## Enemies got stuck on cover instead of going round it

**Symptom** — "make sure the ai for the enemies finds a way around an
obstacle, they are getting stuck".

**Cause** — the only steering was sliding along whichever face an enemy
bumped into (`Arena.deflectionNormal` plus a committed side). It held for a
lone pillar and failed wherever cover made a corner: a boulder against a
boulder, a pillar against a wall, the long edge of the pond. Big bodies had
a second problem: their square hitbox turns to face the player and is 1.41
times as wide on the diagonal, so a route sized to their straight width
caught on corners, and the old slide then fought the route.

**Fix** — `Enemies/Pathing`: a walkable grid per body size over each room,
from `Arena.isClear`, rebuilt when a room is built; A* with no corner
cutting; the route pulled tight to clear straight legs. An enemy that cannot
walk straight at its target follows the route (refreshed every 0.4 s),
planned first for its widest turn, then a tight fit, then flush; the slide
is off while it does.

**Measured** — the same enemy code stepped in a private world, every Level 1
room, enemies spawned across the floor chasing a player parked behind the
room's cover. Moss Slimes 28/165 → 165/165; Brood Slimes 45/63 → 63/63;
Bulwarks 6/36 → 34/36 (the two left squeeze its turned corners through a
gap barely its width, in rooms Bulwarks never spawn in). `Pathing.spec`
pins the planner against the real layouts.

---

## On a phone the skill bar was cut off at both sides and covered the health number

**Symptom** — "the upgrade bar is not fully visible".

**Cause** — two. The skill bar chose its tray by inputs (`TouchEnabled and
not MouseEnabled`), and Studio's phone emulator — like some phones —
reports a mouse too, so it built the ten-slot computer tray, 738 points
wide, on a 401-point screen. That is the same lie CLAUDE.md warns about:
detect a phone by screen size. And the HUD's ScreenGuis ignored every
inset, so on a real phone its bottom would run under the home bar.

**Fix** — the tray is the phone's six-slot one whenever `Device.isPhone()`;
the skill bar, health, dash bars and dash button use
`ScreenInsets.DeviceSafeInsets`. The phone layout is one centred stack, the
dash button lifted above it when the screen is too narrow.

**Measured** — emulator, upright 401 × 778: tray x 47–354 (was −132 to
533), health and dash directly above it, dash button above the stack.

---

## Playtests took about 10 seconds to start

**Symptom** — "why when i start the playtest it takes like 10 seconds to
load everything, will that happen in game". It would: every new server.

**Cause** — `EnemyModel.preload` and `Arena.preload` called
`CreateMeshPartAsync` one mesh at a time, and each call waits for its
download. Level 1 has 47 meshes (37 arena, 10 enemy), at about 0.2 s each,
all before the first room is built.

**Fix** — `Server/Util/MeshTemplates.load` starts every request at once and
waits for them together, so a batch costs about as much as its slowest mesh.

**Measured** — loading the 37 arena meshes in parallel took 0.53 s in a
probe; after the fix the first room was built 1.2 s after Play started.
Studio caches downloads, so a cold server will be somewhat slower, but no
longer 47 round trips in a row.

---

## The Spitter walked in silence, and its seeds never reached the player

**Symptom** — "make sure the spitter projectiles can reach the player and
that it fires from when it spawns".

**Cause** — one number doing two jobs. A ranged enemy's `attackRange` was
both the distance it holds and the distance it may fire from. The Spitter's
was 13.3, it spawned at least 21 studs from the player, and its seeds died
after 16 — so a fresh Spitter walked in before its first shot, and a player
who kept back was out of reach of everything it fired.

**Fix** — `EnemyShot.range`, the distance it may fire from, separate from
the distance it holds. The Spitter's is 70 and its seeds live 70 / 18 s, the
whole room corner to corner. Its attack timer already starts ready, so it
winds up the moment it lands. `Balance.spec` now holds every ranged enemy's
reach at or beyond the range it fires from.

**Measured** — live, Level 1 room 2: first wind-up 0.50 s after spawning,
at the instant it landed, from 27.4 studs; with the player in the far
corner, seeds flew up to 75.8 studs and passed within 2.4 of them.

---

## The pond was a dark hole with no water

**Symptom** — in Studio, the Mossy Pond room's pond drew as a dark hole
ringed by its stones.

**Cause** — the model's water is one flat sheet with no thickness (0.001
studs as imported). Roblox drew nothing for it. Placed at its own depth it
would also have sat under the pond's dark basin.

**Fix** — a part flagged `water` in `ArenaModels` is drawn as a flattened
sphere mesh (a cylinder mesh stays round whatever its size) of the water's
size and place, in the model's teal, flush with the lawn.

**Measured** — capture: the pond is filled to its ring of stones.

---

## Grey space past the arena, and the grass outside the walls read grey

**Symptom** — "make sure the camera cant see any gray space", then "i need
the grass on the outside and to match".

**Cause** — three, stacked. The glade model is 81 studs wide and a desktop
screen sees about 124, so the void showed past both sides. The place's
default `Atmosphere` haze is grey (199, 199, 199 at density 0.3), and
nothing in code set it. And the glade's ground — one mesh, bright lawn
inside and dark grass (53, 88, 41) outside — rendered its outside pale
grey-green as SmoothPlastic. Turning the haze off and the environment
reflection off (`EnvironmentSpecularScale = 0`) both left it pale; only the
material mattered.

**Fix** — the glade's trees, bushes and grass are drawn again 81 studs to
either side over a matte forest floor (`ArenaModels.surround`); the haze is
set from `Balance.Lighting`, forest green; the ground is drawn matte
(`ArenaPart.matte`, Fabric), which keeps the lawn its own bright green.

**Measured** — Studio captures at spawn on all five glades: forest and dark
grass to both screen edges, lawn bright. Hiding the ground mesh alone showed
the pale band was the ground, not the floor plane under it.

**Watch for** — a Studio window in the background drops its render quality
and its shadows, which washes out ground colours and looks like this bug.
Restart Play before judging colour from a capture.

---

## The boss arena's walls stood outside the room

**Symptom** — in Studio, the boss glade's lawn was a third wider than every
other room's, and its walls were 5 studs past where the player was stopped.

**Cause** — the Claude Design boss arena draws its walls bigger (18.5 × 25.5
before scaling, against 14.5 × 22.5), and every glade was scaled ×2.7.

**Fix** — each glade is scaled so its walls land on the log glade's
footprint, which is the room's: ×2.70 for four of them, ×2.11 across and
×2.38 deep for the boss. Its pillar cover moved with it, and since squeezing
narrowed its own forest into gaps, it borrows the log glade's beside it
(`surroundFrom`).

**Measured** — capture with cover boxes shown: boss walls on the room's
edges, all four pillars inside their boxes, forest to both edges.

---

## A picked skill flew to the middle of the bar, and too high

**Symptom** — "when the animation plays for the upgrade to the upgrade bar
make sure it goes into the next open slot, not just the middle of the bar".

**Cause** — two. A skill not yet held has no slot, so `SkillBar.slotPosition`
fell back to the tray's centre. And the celebration overlay placed things at
raw screen positions (`AbsolutePosition`), but the overlay itself starts
above the GUI inset — its own AbsolutePosition is (0, −58) on a Studio
desktop — so the icon, rays and flash were all drawn 58 px too high.

**Fix** — a new skill aims at the first open slot (the one it will take), a
held one at its own slot, both at the icon disc rather than the slot's
middle; and `stepOverlay` subtracts the overlay's AbsolutePosition from
every screen position it places.

**Measured** — the icon's last frame at (841, 863) against the open slot's
disc at (842, 865); before, (1166, …) for the bar's centre and 58 px high.

---

## Phone layout flipped back to the computer one mid-run

**Symptom** — in Studio's phone emulator the HUD came up in its phone
layout, then a draft opened at the computer's size and the health bar
jumped back to the bottom centre.

**Cause** — "is this a phone" read the input flags: touch and no mouse,
then touch and no keyboard. The emulator reports touch only at first, then
mouse *and* keyboard as soon as the Studio window has focus, so the answer
changed under a running game.

**Fix** — `Device.isPhone` is a touch screen whose short side is under 600
points (`CameraFit.isPhone`): the screen's size, which the emulator and a
real phone agree on.

**Measured** — in the emulator at 401 × 778, the phone layout held through
a whole draft: health 300 × 30, skill bar 307 × 77, cards 82 × 202 against
67 × 165 before.

---

## Player killed again behind the end screen

**Symptom** — the server log read "died" twice for one death, the second
while the Defeat screen was up.

**Cause** — the end screen made the run wait for its button instead of
restarting after 2.5 s. Roblox respawns a character after 5 s, binding it
at full health, and the arena behind the screen was still running: enemies
walked over and killed the new character, again and again for as long as
the screen stayed up. The old timer had always beaten the respawn.

**Fix** — `RoomController.isOver()`, and the server's Heartbeat holds the
world still while it is true, exactly as it does behind a card screen.

**Measured** — walking into enemies for 8 s behind the Defeat screen: one
"died" in the log, then a clean restart on TRY AGAIN.

---

## End screen rays spilled out past the panel

**Symptom** — the Victory screen's sun rays carried on across the dimmed
game beside the panel.

**Cause** — the rays sit in a CanvasGroup that should clip them to the
panel's rounded edge, and the ScreenGui used `ZIndexBehavior.Global`.
Under Global the CanvasGroup did not clip; a test group under Sibling did.

**Fix** — `UI/EndScreen` uses Sibling. The background gradient is also on a
plain frame now, with only the rays and glow in the CanvasGroup.

**Measured** — capture with Sibling: no ray outside the panel. Also found:
a hard horizontal seam across a capture is not necessarily on screen. One
here was red 17 → 0 with green and blue unchanged, at y = 688, a 16 px
JPEG block boundary — the capture's compression, not the UI.

---

## Card text pulsed big and small for a second after a click

**Symptom** — "when you click on one of the upgrade cards the text still pops
big and small over and over for about a second".

**Cause** — two springs stacked on the card's size. Selecting a card fired a
Balatro-style juice whose scale term was a decaying sine (about eight swings
in 0.4 s), and the selection size itself (1.0 → 1.1) ran on an underdamped
spring that overshot and rang. Text inside a scaled card swells and shrinks
with it, so the whole card read as throbbing.

**Fix** — `UI/Cards/DraftScreen`: the juice on select, deselect and confirm
keeps only its rotation wobble (scale amount 0), and the selection size eases
exponentially toward its target with no velocity, so it cannot overshoot.

**Measured** — a probe counted every change of direction in the card's
`UIScale` from click to rest: 0 reversals, peak exactly 1.10, the target.

---

## Arrows hit a pillar beside an enemy in plain view

**Symptom** — "some of the hits did not hit the enemies". Playtest clip
(2026-10-22, 1:49–1:52): a beetle half out from behind a pillar, fully
visible, and three seconds of arrows thudding into the pillar's corner.

**Cause** — by design, the archer aimed at the nearest enemy's *centre*
whatever stood in the way ("cover is a damage penalty"). The centre was just
behind the corner, so every arrow struck it, while the half of the enemy the
player could see was never aimed at.

**Fix** — `Shared/Combat/Aim`, used by the server's firing and the client's
prediction alike: nearest enemy with a clear line of fire (a box the arrow's
width swept against the arena's blockers), trying its centre and then each
edge, so a half-hidden enemy is shot in the half that shows. Only if no
enemy has a clear line does it aim at the nearest anyway. The owner asked
for the change; `Targeting.nearest` remains for ricochets.

**Measured** — `Aim.spec` rebuilds the clip's scene with a real pillar:
the centre line blocked, the edge line clear, and the edge chosen. Live, 59
of 60 arrows landed over a minute of play.

---

## Card text kept moving while a card was hovered

**Symptom** — "the card text keeps moving whenever they are hovered over".

**Cause** — the draft screen tilted a hovered card toward the pointer every
frame (`(pointer − 0.5) · 8°`) and kept a quarter of its idle sway, so the
whole card, words included, never stopped turning under the mouse.

**Fix** — after Balatro: a hovered or picked card holds still. No sway, no
pointer tilt; it lifts, grows a little, and gives one short "juice" — a
scale pop and a wobble dying away over 0.4 s (`sin(50.8t)` with cubic
fall-off, `sin(40.8t)` with square) — on hover, select, deselect and
confirm, then stops.

**Measured** — live, with the mouse resting on a card: rotation range 0°
and vertical drift 1 px over its last 0.6 s, while the unhovered card beside
it still floated ±1°.

**Then** — "do not change the text layout at all": scaling a card made
Roblox re-wrap its words (Diagonal Arrows' description jumped from 91 to
110 px wide at 1.05). Hover now only lifts the card — no scale, no turn,
no juice — and `CardBuilder` breaks the name and description into lines
once at the card's own size with wrapping off, so even the select pop
scales the same lines rather than reflowing them.

---

## Arrows blocked by cover looked like they failed

**Symptom** — a long-standing rough edge: an arrow that hit a pillar or a
wall just vanished, so cover read as a bug rather than a rule.

**Cause** — the only feedback was a ball the arrow's own width that faded in
0.18 s — too small and too quick to notice in a busy fight.

**Fix** — `ProjectileRenderer.spawnImpact`: a blocked player arrow now sticks
in the surface for about half a second, quivering to a stop, with its tip
buried 0.3 studs in. A ring flashes flat on the surface, and four chips fly
back off it. Bounces get the ring and chips without the arrow. It is still
not a hit effect: no number, nothing flashes.

**Measured** — in 20 s of live play, 12 of 12 stuck arrows had the tip
inside a blocker and the fletching outside it.

---

## The walls flickered while moving

**Symptom** — "the walls is clipping when moving". The side walls and the
wall-top corners shimmered, only while the camera moved.

**Cause** — z-fighting from the art pass's dressing. The lamp columns were
exactly as thick as the side walls and centred on them, so each column's
faces lay in the same planes as the wall's faces, in a different colour. The
side wall caps ran the full room length and overlapped the end caps at all
four corners, with their tops in one plane. Two opaque coplanar faces have no
front; the renderer's answer flips as the view changes. (The default
baseplate did the same to the floor in Phase 1 — see `clearDefaultBaseplate`.)

**Fix** — the columns stand 0.2 studs proud of the wall on both faces, as
pilasters, and the side caps stop where the end caps begin.

**Measured** — a probe of the live arena for overlapping coplanar visible
faces found 28 before (both faces of all ten columns against their walls,
and the cap tops and ends at the corners) and 0 after.
`Arena.spec` now fails if any two visible arena parts share a face.

---

## Knocked-back enemies left their bodies behind

**Symptom** — "the enemy models are not following the ring that is getting
knocked back". The target ring slid away with the hit; the body stayed put.

**Cause** — the knockback slide and the end-of-frame separation moved the
hitbox with `hitbox.Position = …`. A WeldConstraint only carries its other
parts when a part's **CFrame** is set; a Position write moves the hitbox
alone and silently re-welds the body at the new offset. So the body stayed
offset for the rest of the enemy's life, and arrows struck an invisible box
beside the visible enemy. The old instant knockback had the same bug, just
too fast to notice.

**Fix** — every move goes through `placeHitbox`, which sets the CFrame
(position plus the enemy's turn). Knockback back to 3 studs at the same
time (owner's call).

**Measured** — 0.000 studs of drift between body and hitbox across 38,320
body-part samples with 12 knockback hits. `tests/EnemyModel.spec.luau` pins
both that CFrame carries the body and that Position does not.

**Watch for** — any new `hitbox.Position =` on an enemy. Set CFrame.

---

## The killing blow showed no damage number

**Symptom** — found while restyling damage numbers: the hit that finished an
enemy drew no number, so the strongest moment of a fight was the invisible
one.

**Cause** — `EnemyManager.damage` fires `EnemyHit` only while the enemy
survives; a killing blow fires `EnemyDied` instead, which carried only a
position.

**Fix** — `EnemyDied` carries the blow's amount and kind, and the client
draws it like any other hit.

**Measured** — 10 of 10 kills drew a number in a clean run; with crits and
burns on, killing blows arrived as Hit 2, Crit 7, Burn 2 and every one was
drawn in its own style.

---

## Turned enemies' hitbox corners poked into pillars

**Symptom** — found by a clipping probe, not reported: hitbox corners up to
0.62 studs inside pillars.

**Cause** — `Arena.resolve` kept an enemy's *centre* half a hitbox from a
face, which is exact only while the square hitbox is square-on. It turns
with the enemy, and at 45° a corner sits 2.12 studs from the centre.

**Fix** — `Arena.resolveBox` takes per-axis half-widths; enemies resolve by
their footprint at their current turn, again after turning each frame, and
in knockback and the end-of-frame separation.

**Measured** — 0 hitbox corners inside a pillar across 2,819 enemy samples
in 5 rooms (was up to 0.62 studs). 173 tests pass, including a turned square
at 0/20/45/70° ending clear of a pillar.

**Watch for** — the Bulwark in Teeth: turned 45° it needs 8.49 studs and one
channel there is 8.4. It is squeezed, never unshootable. And probes: see the
`GetPartBoundsInBox` note in `CLAUDE.md`.

---

## Enemy orbs crawled at a third of the reference's speed

**Symptom** — measured, not reported: Spitter and Lurker orbs at 4–4.4
studs/s, against 0.27–0.40 room-widths a second (~12 studs/s) in the
footage. The Spitter's own comment asked for the teardown's 8–20 band.

**Cause** — the same as the arrows: scaled down with the room rather than
measured, twice over.

**Fix** — Spitter and Lurker 12, Lancer 14 → 28 (the footage's fast red
shot, one sample). Each lifetime adjusted so reach is unchanged: only speed
moved.

**Measured** — tracked in the footage with camera drift removed (static
objects read 2–10 px/s, so the correction holds). In Studio, the Lancer's
drawn orbs measured 27.5–27.8 studs/s, and none was drawn overlapping
the player across 162 orb frames.

**Watch for** — difficulty. These are the biggest single jump enemy fire
has had, and the Lurker's point-blank fan now arrives about 0.15 s after
its tell instead of 0.45 s.

---

## Arrows did not stop at the enemy's hitbox

**Symptom** — "make the projectiles stop when they hit the hitbox of the
enemy". Mostly the arrow vanished before it reached the enemy it hit.

**Cause** — two halves. The flight left a stopped arrow with its *centre* on
the contact point, half its length inside the body. And the renderer released
the part on the same frame the flight ended, so the stop was never drawn: at
190 studs/s the last frame shown could be three studs short.

**Fix** — a projectile that stops is left where its box first touches, with
its tip on the surface (`RaycastResult.Distance` along the cast). One that
carries on (pierce, bounce, a body already struck) still moves to the contact
point, inside, because left merely touching, every following cast finds the
same body again and the arrow stalls on its surface. The renderer draws a
stopped arrow for one more frame before releasing it.

**Measured** — `ProjectileFlight.spec` checks that a 190 studs/s arrow stops
with its tip within 0.05 studs of the body's face.

---

## Bouncing and piercing arrows stopped dead on screen

**Symptom** — found auditing the projectile code against the reference video,
not reported. With Ricochet (then a wall bounce) or Piercing Shot, drawn
arrows stopped at the first wall or enemy, while damage kept landing further
on with nothing visible causing it.

**Cause** — two flights. `ProjectileSystem` bounced and pierced;
`ProjectileRenderer` had its own simpler step that stopped every arrow at its
first contact, whatever the loadout. The same class of bug as #25: the client
showing a different shot from the one the server fired.

**Fix** — one flight. `Shared/Combat/ProjectileFlight` holds the sweep, the
overlap pass, bounces and pierce, and both sides step through it, answering
contacts through a `Contact` table: damage on the server, a spark on the
client. Server-invented shots (chain, ricochet) carry the body they leave
from, so the drawn arrow does not stop inside it.

**Measured** — loadout of Ricochet 2, Bouncy Wall 2, Piercing Shot 1 and
Diagonal Arrows: 185 drawn wall bounces and 13 drawn ricochets in 2,838 arrow
frames. In a clean run, 0 of 98 arrow frames inside an enemy, with 48 hits
from 63 volleys. `tests/ProjectileFlight.spec.luau` pins bounce, pierce,
the ignored source body and footage-speed hits.

**Watch for** — any change to how a projectile moves made in
`ProjectileSystem` or `ProjectileRenderer` instead of `ProjectileFlight`.

---

## Arrows ten times slower than the reference

**Symptom** — "make sure that projectiles are reacting the same as the video".
Measured at 1080p, 60 fps: Archero 2's arrows cross about 5.5 room-widths a
second. Ours did 0.5.

**Cause** — the speed was scaled down with the room when the room was rebuilt
to Archero 2's proportions, rather than measured. Speed was never in the
measurements table, so nothing caught it.

**Fix** — `Projectile.speed` 17.4 → 190, lifetime held at 45 studs of reach.
At that speed an arrow covers more than its own length a frame, which breaks
the overlap pass's assumption, so `ProjectileFlight` sub-steps flight at
`maxStepTravel` (1.2 studs, under half an arrow). The arrow trail became a
length (4 studs) rather than a lifetime, or it draws across half the room.

**Measured** — 160 tests pass, including a 190-studs/s arrow at 30 fps
landing on a body in its path and a body appearing inside a fast arrow.

**Watch for** — `maxStepTravel` reaching half the arrow's length:
`HitDetection.spec` fails at exactly 1.5, and it should.

---

## Ricochet bounced off walls; Archero 2's bounces between enemies

**Symptom** — the video's card reads "Bullets can bounce between monsters,
+1 bounce". Ours bounced off walls.

**Fix** — Ricochet now fires a new arrow from the point of contact to the
nearest enemy this chain has not struck, within `ricochetRange` (14), at
`ricochetDamageScale` (0.7). The wall bounce survives as its own card,
Bouncy Wall. Diagonal Arrows narrowed from ±45° to the footage's ±30°.

**Measured** — 19 ricochets announced in one run, each leaving 3.4–4.4 studs
from the centre of the enemy it hit, which is the surface of a 3-stud body.

---

## A shot enemy could be knocked into another for a frame

**Symptom** — found while verifying the larger room, not reported: four
overlap frames in one run, one of them 1.8 studs deep.

**Cause** — frame order. Separation ran at the end of the enemy step, but
projectiles resolve *after* that, and a hit knocks its enemy back two studs —
often into whatever is behind it. The overlap then stood until the next
frame's separation.

**Fix** — separation moved to its own call, `EnemyManager.resolveOverlaps`,
run last in the server loop after everything that can move a body.

**Measured** — before: 4 overlap frames, worst 1.8 studs. After: 0 overlap
frames across 1,921 with 12 knockback hits in the run. Not a controlled A/B —
the hit count before was not recorded — but consistent with the cause.

**Watch for** — anything new that moves an enemy (a pull, a push, a
teleport). If it runs after `resolveOverlaps`, it reopens this.

---

## Enemies spawned standing inside each other

**Symptom** — found while verifying the move to Archero's proportions, not
reported: 102 overlapping enemy-pair frames in one run, where the old room
showed almost none.

**Cause** — the spawn scan kept new enemies away from *players* and nothing
else, so two members of one wave could be picked from neighbouring grid cells
and arrive inside each other. In a ninety-stud room that was rare enough to
hide. At 28 studs wide it happened every wave. A second cause sat behind it:
the separation pass only closed a quarter of an overlap per side per frame,
and in a small room where everything converges on the player, steering
pushed bodies back together faster than that.

**Fix** — `clearOfEnemies` in the spawn scan, so a wave's members are placed
apart from each other as well as from the player; and separation now
resolves the whole overlap each frame, leaving bodies exactly touching.

**Measured** — one run: 260 brushing frames, worst 0.66 studs deep. After:
worst **0.014 studs** — floating-point touching — and 0 frames reaching even
a quarter-stud.

**Watch for** — any change that makes rooms smaller or more crowded. Density
is what exposes this, not code.

---

## The Bulwark copied the player's movements

**Symptom** — "there is a bug on level 4 where the giant enemy mirrors the
movement of the player". Room 4 is the first room with a Bulwark in it.

**Cause** — not its movement. Measured: at range it chases normally, two to
three studs a second, loosely towards the player. The problem was *facing*.
Every enemy snapped to face the player every frame with `CFrame.lookAt`, and
the Bulwark's shield is wider than its body — so the whole slab swung in
exact step with every move the player made. Strafing past it at six studs, it
turned up to 30.7° in a single frame and 315° in three seconds. The player
could also walk inside its hitbox, since enemies deliberately do not collide
with the player, and crossing its centre flipped it straight round.

**Fix** — a `turnRate` per archetype in `Balance`, and facing turns towards
the player by at most that much per second instead of snapping. The Bulwark
turns at 90°/s; a Charger at 540. Facing is presentation only — every shot is
aimed separately — so this changes how an enemy looks, never how hard it is
to dodge.

**Measured** — the same close-range strafe, before and after: largest
single-frame turn **30.7° → 3.1°**, the remainder being two server frames
arriving together over replication. It now trails the player at its cap
rather than tracking them exactly.

**Watch for** — any enemy that seems to copy the player. Check the facing
before the steering. `tests/Balance.spec.luau` requires every archetype to
turn and none to snap, and no bigger enemy to turn faster than a smaller one.

---

## Front Arrow's extra arrows missed the target they were aimed at

**Symptom** — "the front arrow upgrade should not go out in a v shape it
should be one next to the other in a straight line parallel, make sure they
are close enough so both will hit the target".

**Cause** — Front Arrow was built on `Stages.spread`, an angular fan. A fan
separates with distance, so at range only the centre arrow reaches the enemy
every arrow was aimed at. Archero 2 renders the same upgrade as a tight
parallel lane, confirmed from the reference footage.

**Fix** — a `lateralOffset` on the spec and a `Stages.parallel` that offsets
extra arrows sideways on the same heading. `ShotPipeline.spawnPoint` places
them, and the server, the client's prediction and the renderer all call it,
so the lane is a lane in the simulation *and* on screen.

**Measured** — live, one stack: two arrows both on angle 0, starting 0.84–0.85
studs apart against a configured 0.85, centred on the aim line.
`tests/AbilityEffects.spec.luau` holds the full four-stack lane inside the
narrowest enemy's hitbox, so widening the spacing far enough to miss again
fails a test.

---

## Blast Arrows exploded invisibly

**Symptom** — "the bomb upgrade needs to be more pronounced so the player
knows that the bomb is exploding".

**Cause** — splash damage was applied server-side with no event at all, so
enemies near the target simply died for no visible reason.

**Fix** — an `Explosion` remote carrying the real radius, and a client effect
in two parts: a ground ring that snaps to the true radius and only fades,
because the area *is* the information, and a core flash that expands so it
reads as a detonation. Light shake, gated on tier.

**Measured** — 17 explosions fired, 17 rings drawn, at the radius one stack
grants.

---

## The player could walk around behind the upgrade screen

**Symptom** — "make sure when the player levels up and unlocks an upgrade
that they cant move when the upgrade screen is there".

**Cause** — the server froze the world and the client froze firing
prediction, but movement and the dash read neither. The player crossed a room
nothing else was running in, and reappeared elsewhere on choosing.

**Fix** — one `RunPaused` flag on the client, read by movement, prediction and
the dash, rather than three copies of it. Movement is actively told
`Move(zero)` so the Humanoid does not coast.

**Measured** — partially. `tests/RunPaused.spec.luau` pins the flag, but the
movement half needs real input and `VirtualInputManager` is capability-blocked
over MCP, so walking behind the cards has been reasoned about rather than
driven. If it still happens, the wiring in `MoveController.step` is where to
look.

---

## Abilities did nothing, and arrows stopped connecting

**Symptom** — two complaints, one cause: "the player projectiles are missing
again" and "the abilities dont actually change what is happening".

**Cause** — the client draws its own predicted volley and deliberately skips
the server's copy to avoid double-drawing. Its pipeline was never given the
loadout, so it drew **one unbuffed arrow for the whole run** while the server
fired the real ones at angles nothing on screen reflected. The arrow the
player watched was not one of the arrows that existed — so abilities appeared
to do nothing, and shots appeared to pass through enemies that a different,
invisible arrow was busy killing.

`LocalFiring` had carried a comment since Phase 1 saying precisely this would
happen if Phase 3 did not replicate the stage list. Phase 3 did not.

**Fix** — `ClientStats` now carries the ability stack counts and the attack
cooldown. Stages are functions and cannot replicate; counts can, and
`AbilityEffects.stages` rebuilds the identical pipeline on either side. The
prediction rebuilds on every grant rather than per volley.

**Measured** — server arrows fired versus arrows actually drawn, over one
window with Front Arrow taken: **99 fired / 21 drawn (21%) → 112 fired / 112
drawn (100%)**, every volley two-arrow.

**Watch for** — anything the client predicts. Movement, firing rate and volley
shape are all predicted here, so every one of them needs its inputs
replicated. `tests/AbilityEffects.spec.luau` now pins the contract: whatever
`clientStats` carries must rebuild the server's volley exactly.

---

## Prediction froze for the rest of the run after one draft

**Symptom** — found while verifying the fix above, not reported: after a card
screen, the client drew almost nothing.

**Cause** — the pause that stops the client predicting during a draft was
lifted in the card button's own callback. Any choice that did not go through
that click — and any click that was missed — left prediction paused for ever,
while the server went on firing arrows nobody could see.

**Fix** — resume on the next `PlayerStats` from the server instead. The server
sends it on every grant and every run reset, so it means "the world is running
again" however the choice was made. The button still clears it too.

**Measured** — choosing by remote without touching the button: 21% agreement
before, 100% after, with 0 phantom arrows drawn during a deliberate one-second
pause on the card screen.

**Watch for** — any client state whose *exit* depends on a UI callback. The
entry can be a UI event; the exit has to be something authoritative, or a
single missed input strands the player.

---

## All three draft cards drawn on top of each other

**Symptom** — a level-up offered what looked like one card. The other two were
behind it, exactly aligned.

**Cause** — `clearCards` used `ClearAllChildren` on the card holder, which
destroyed the `UIListLayout` along with the cards. `show` clears before it
builds, so this bit on the *first* offer and every one after: with no layout,
three cards sized `UDim2.new(1, 0, 0, 108)` all resolve to the same position.

**Fix** — clear only the `TextButton`s and leave the layout alone.

**Measured** — before: 3 cards, 1 distinct Y position, no layout present.
After: 3 cards at y = 296 / 418 / 540, spaced by exactly the card height plus
the configured padding, layout intact. Confirmed on a *second* consecutive
offer, since that is the path that clears an existing screen.

**Watch for** — any Roblox UI built once and refilled later. `ClearAllChildren`
takes the constraints, layouts and corners with it, and the result is not an
error — it is a layout that silently stops applying.

---

## A passing test run against code Studio was not running

**Symptom** — the in-Roblox suite passed with a plausible test count while
newly added specs were silently not running at all.

**Cause** — `rojo serve` keeps its process alive after the Studio plugin has
stopped being connected to it; branch switching triggers this. Studio then
goes on running whatever it had when the link broke. Nothing reports an error
at any layer: the suite runs, the old specs pass, and the count only looks
wrong if you already know what it should be.

**Fix** — none in code; this is a procedure. After any branch switch or
`rojo serve` restart, verify the link before trusting an in-Roblox result:
read the `.Source` of a file you just changed and check the change is in it.
Restarting `rojo serve` drops the plugin and reconnecting is a manual click in
Studio.

**Measured** — a suite reporting `PASS — 89 tests` while two new specs worth
31 tests were absent from `ServerStorage.Tests` entirely. The same probe after
reconnecting reported 120.

**Watch for** — any in-Roblox result that does not change when you expect it
to. The stale read is the default failure here, not the exception.

---

## Lurker surfaced outside its own warning marker

**Symptom** — "im not sure when it is disappearing and when it is coming back".

**Cause** — The ground marker was sent from wherever the Lurker was when the
0.75s warning began, and then it *kept travelling underground for the whole
warning*. At burrow speed that is about ten studs, against a marker 6.5 studs
across. So it routinely came up nowhere near the circle it had just drawn.

**Fix** — The marker is a promise, so the trip now ends when the promise is
made: the position is resolved out of any obstacle and frozen, and the
underground steering is gated on `surfaceTold`. See `EnemyManager.stepEnemy`.

**Measured** — distance from marker centre to where it actually surfaced:

| | mean | worst | surfaced fully outside the marker |
|---|---|---|---|
| before | 6.14 studs | **27.24** | 3 of 10 |
| after | 0.24 studs | 0.40 | 0 of 8 |

**Watch for** — any future "it hit me and I was not warned" report about the
Lurker. The counterplay is entirely "step off the circle", so a marker that
lies costs this archetype its whole reason to exist.

---

## Enemies standing inside each other

**Symptom** — visible clipping once archetypes got bodies; two merged
silhouettes read as one target.

**Cause** — Separation existed, but only as a soft force folded into an
enemy's *desired heading*, so it applied **only while the enemy was moving**.
Once one reached its hold distance it stopped, the steering stopped being
applied, and nothing pushed it back out of whatever it had drifted into. It
also used a flat 3.5 studs, which is narrower than a Bulwark.

**Fix** — A positional pass after the step loop that guarantees bodies never
intersect, measuring against real hitbox sizes, pushing both halves of a pair
back through `Arena.resolve` so a pair against a wall is not separated through
it. It is a nudge per frame rather than a snap, so crowds settle. The old
steering is kept: it keeps a moving group loose, this stops bodies merging.

**Measured** — overlapping pairs per frame, across 1801 frames: **348 → 38**,
worst remaining penetration 1 stud (bodies grazing while converging).

---

## Player arrows passed through enemies

**Symptom** — "sometimes the projectile hits the enemy and it does not damage
it", and "sometimes it damages the enemy and then goes through it".

**Cause** — **A shape cast ignores anything it already intersects when it
starts.** The arrow's box is 4.2 studs long and centred on the simulated
point, so there is a 2.1-stud region in front of it the sweep cannot see into,
while one frame of travel is only 0.93 studs. Measured: a target overlapping
the box by 0.1 studs reports a clean miss, and so does one dead centre.

Nothing static can get in there — a pillar's gap shrinks by exactly one frame
of travel per frame, so the sweep always catches it. A *moving* target can: a
Charger closes at 63.5 studs/s against a sweep covering the arrow's own 0.93,
so the gap goes from positive to deep inside the box between two frames. From
then on the box carries the enemy along inside itself.

**Fix** — The overlap pass already existed and already did the right thing; it
was gated to run once at spawn. It now runs every step. The client mirrors it,
which fixed the second symptom — the server stopped the shot and the renderer
did not. Separately `EnemyManager.damage` reported whether it *killed* rather
than whether it *landed*, and the caller discarded that and returned true
regardless.

**Measured** — drawn-arrow frames whose centre sat inside an enemy hitbox:
**46 of 1271 (3.61%) → 0 of 1284**, worst single arrow 8 frames → 0.

**Watch for** — this is the third time hit detection has broken. Any
"projectiles do not connect" report starts here. `tests/HitDetection.spec.luau`
pins the engine behaviour the fix compensates for.

---

## Enemy bodies could have broken hit detection

**Symptom** — none yet; this is the trap that was avoided when archetypes got
bodies.

**Cause** — Giving an enemy decorative parts makes it very easy for one of
them to answer raycasts, which silently widens the hitbox the whole combat
system is built on.

**Fix** — The hitbox is invisible and remains the only queryable part. Every
skin part has `CanQuery` off and is welded to the hitbox, so the shape the
server sweeps is unchanged.

**Measured** — in a live room: 0 skin parts answering raycasts, hitbox sizes
unchanged, 0 studs of drift between skin and hitbox after 2.5s of walking.
`tests/EnemyDesigns.spec.luau` additionally enforces that a body fits inside
its hitbox *and* fills it — both directions are the same complaint, since a
body wider than its box gives shots that visibly connect and do nothing, and a
body smaller gives shots that visibly miss and damage anyway. It caught the
Lancer at 59% of its own width on the first run.

---

## Earlier fixes

These predate this log and are recorded in `CLAUDE.md` under "What first run
fixed" and "Testing over MCP, learned the hard way":

- **Chargers deadlocked against pillars**, soft-locking the room. The normal
  was measured at the probe point rather than at the body, and the slide side
  was re-decided every frame.
- **The Burrower dived exactly once.** The dive gate and the hold distance
  were the same number.
- **Waves spawned on top of the player.** Rooms are populated before any
  session exists, so the exclusion check measured against an empty list.
- **Room 1 ate every arrow** — 41 of 45 player shots hit an obstacle placed
  across the spawn's sight-line. The test written for that change checked that
  the room stayed uncleared, which passed *because nothing could be hit*. The
  wrong thing was verified.
- **Enemy projectiles vanished into walls** on the client, because the
  renderer used one filter containing arena blockers for every faction, while
  the server flies enemy shots straight over them.

## King Bloblin's lash arm had no substance, and no red line warned of it

**Symptom:** the owner: "the arm that he throws has no substance and there is
no red line that tells you where he is attacking next".
**Cause:** two. The chain's stretch (`ModelClipStretch` on `LashRoot`) scaled
every link along the lane, and only the fist was in `stretch.keep`, so the
links were squashed to thin slabs (0.6 studs deep) when thrown. The lane was
small, gapped tiles of pale salmon Neon (255, 90, 42 pulsing to 255, 194, 166),
0.12 high and 45% clear, starting under his body, where nothing showed.
**Fix:** every `LashLink_N_Joint` is in the King's `stretch.keep`, so the lane
length spaces the links and never resizes them. The lane is strong red
(`Balance` `laneColor` 225, 25, 25), its tiles nearly touching, 0.2 high, 25%
clear while tracking and opaque once locked, and it starts `laneStart` (3.3)
out, at his edge.

## King Bloblin's thrown arm vanished once every link was kept at its size

**Symptom:** after the links joined `stretch.keep`, the lane locked and the
strike landed with no arm at all; at the strike his `LashFist` measured some
34,000 studs from him.
**Cause:** `ModelClip.pose` undid the stretch on a kept joint in the joint's
own axes. The links are turned against the chain, so `S(s) · R · S(1/s)` is
not the identity but a shear by up to `1/s`, and a lash starts with the
stretch near zero (`1/s` clamped at 1000). The fist alone had got away with
it because it lies along the chain.
**Fix:** a kept joint (listed in the stretch with its parent) has the stretch
undone in the parent's axes, `S(1/s) · R · S`, which cancels exactly however
it is turned. `ModelClip.spec` pins a link turned 45° at stretches of 0.001,
0.3 and 4.

## King Bloblin's lash arm drew as pale specks, though its parts were full size

**Symptom:** the owner, again: "the arm that he throws has no substance". With
the links placed and sized right (1.3 to 1.8 studs, spaced 1.2 to 1.5 from 3.5
to 17 studs out), all that showed were small pale dots along the line.
**Cause:** the GLB rests the chain tucked away at a thousandth of its size, so
the importer uploaded each link's mesh at that size (`MeshSize` 0.001; sizes
around 0.0003 in `ImportedModels/KingBloblin`). Scaled back up 1,500 times,
the mesh keeps too little of its shape to draw as a block.
**Fix:** `EnemyModel.importedDesign` builds a tucked part (under
`TUCKED_SHARE` of the model's largest part) as a plain block of its colour
instead of its mesh; in the blocky style each link is a cube anyway. Look at
`MeshSize`, not `Size`, when a mesh part draws smaller than it measures.

## Upgrade effects imported as up to 771 parts, and ten with pieces crushed to specks

**Symptom:** found before shipping. The 44 upgrade-card effects came out of
Claude Design as 2,775 parts, one per cube (Heavy Blade alone was 771),
which would have been cloned and posed on every hit. Ten imports also had
pieces at a thousandth of a stud (Heal's pour, Precision's lit ring,
Momentum's lit segments, and others), so they would have drawn as specks.
**Cause:** Claude Design exports every cube as its own mesh. A piece hidden
until its clip grows it rests at zero scale, and Roblox imports a mesh at its
rest size (the same fault as King Bloblin's lash links).
**Fix:** `assets/models/effects/optimise_effect.py` runs before import:
- It merges what moves together, and bakes colour into vertices.
- It splits Neon by the importer's own `NEON_GLOW`.
- It rests hidden pieces at full size, with every clip that doesn't scale them
  holding them at zero.
- It culls buried faces. Strength's voxel cuffs are rebuilt rather than
  decimated, because decimating melted them into a blob.

The result is 1,952 parts down to 240. `tests/UpgradeFx.spec` holds every
effect to `Balance.UpgradeFx.maxParts`.

## Trees outside the arena clipped into each other as the camera moved

**Symptom:** the owner: "the clipping is on the trees outside of the arena".
After #240 moved the ambience clear of the crowns, the trees themselves still
cut through one another as the view slid with the player.
**Cause:** the imported forest had six pairs of neighbouring crowns running
into each other (up to 0.82 studs), four trunks reaching into the next tree's
crown, and one pair of trunks touching. An earlier check missed it: it
measured each crown as a shrunken circle, not by its full blocky box.
**Fix:** `tools/forest_to_luau.py` separates trees before writing
`Config/GladeForest`. Each tree (trunk and crown together) is pushed apart
from any tree it overlaps, along the smaller overlap, with a 0.3-stud gap,
and the move goes to whichever tree it takes away from the room. 17 trees
moved, at most 1.1 studs. Measure trees by their full boxes, not circles.

## Studio imports piled up in the Workspace again

**Symptom:** the owner: "i feel like there are a bunch of models in the
playtest that should not be there". The Workspace held 124 children and 11,192
instances -- 17 unnamed `AuxScene` imports at 10,461 instances between them, 34
unnamed `Scene` imports, every area-1 weapon already wired by id, 33 Tripo
imports named by arena, three generations of lobby kit, and
`thornwood untextured egg arena 2 (1)` twice.
**Cause:** the same cause as 2026-10-24, when 65 had piled up and a playtest
ran at 26 FPS. `docs/PIPELINES.md` has said ever since that an import moves to
`ServerStorage.Imports` as soon as a dump reads it, and that only fresh,
not-yet-dumped imports belong in the Workspace. Nothing enforced it, so ten
days later there were 122 more. A rule nobody can run is a rule that decays.
**Fix:** `tools/studio/tidy_imports.luau` -- one `execute_luau` call that moves
everything but Camera and Terrain into `ServerStorage.Imports` and says what it
moved. Moving, not deleting: both dump scripts read that folder, so the
imports stay dumpable, which matters because `imports_to_luau.py` prunes every
module it does not regenerate. Ran it: 122 models, 11,314 instances, Workspace
down to Camera and Terrain, 722 tests pass in Play and the server boots, builds
its arenas and runs a session clean. Write the command, not the convention.

## `tools/ship.sh` reported a merge and shipped nothing

2026-11-04. `tools/ship.sh` printed `PR #414`, `! Pull request #414 was already
merged`, and then `Merged #414: <main's existing commit>` — and exited 0. The
commit it was given never reached main, and `gh pr merge --delete-branch` took
the local branch with it. The work survived only in the reflog.

The cause is `gh pr view "$branch"`, which resolves a branch name to **any** pr
that ever used it, merged ones included. `phase-3/drowned-pet-attacks` had been
used three days earlier for #414, so the script adopted that pr, "merged" the
already-merged thing, and reported success.

Two things made it dangerous rather than merely wrong: it read as a normal
successful ship, and it deleted the branch. A script that deletes work must be
certain it has saved it first.

Now it asks for an **open** pr by that head (`gh pr list --state open`), so a
reused branch name opens a new pr instead of adopting a dead one.

Reuse a branch name and git is happy; GitHub remembers.

## `glb_clips_to_luau.py` deleted seventeen modules nobody asked it to

2026-11-04. Running `python -I tools/glb_clips_to_luau.py` to generate clips
for seven new effect GLBs also removed seventeen modules from
`Config/ModelClips`: every one not named in `assets/models/model_clips.json`.
Five are the Drowned Village pets `tools/pet_motions.py` writes. The other
twelve are Thornwood pets that the manifest has never listed (their modules
arrived in #402). The script now prints `not listed, kept: <name>` and deletes
only with `--prune`.

The generator does not format its output. Straight after a run, `git diff`
shows every module changed by hundreds of thousands of lines. Run StyLua on the
folder first: with that done, the diff against the committed modules is empty.
This entry first read that diff as the GLBs failing to reproduce the modules.
That was wrong, and they reproduce them exactly.

## Studio captures are one flat dark grey, in Edit and in Play (2026-11-05)

Studio draws no 3D while its window is minimized, and `screen_capture` then returns a uniform
(28, 30, 34) with the GUI over it. `execute_luau` carries on working, so it looks like a fault in the
game. Restore the window. Do not use computer-use `open_application` for it: that launches a second
Studio. Restore the running window by its handle instead.

## WASD does nothing, with a controller plugged in (2026-11-05)

`GuiService.SelectedObject` stayed set after the intro (on the SANDBOX tab in Studio), and while it is
set Roblox marks every key press processed, so `MoveController` dropped them. The arrow keys too. The
player stood still in the tutorial with only a blue ring round a menu button to show why. The movement
keys now ignore `processed` unless a text box has focus.

## The class screen opened over the title (2026-11-05)

`UI/ClassScreen` opened as soon as the profile arrived and `InLobby` was true, and the lobby is the
state the server boots in, so a new player chose a class before seeing DYL.DEVS, then got a loading
screen, then the title. It now waits for `RunPaused.beforeArrival()` to clear and two seconds more,
which is how long the story's end takes to become a tutorial.

## A body falling into the void behind the title (2026-11-05)

`onCharacterAdded` left a body where it spawned while `atTitle`, which is over the arena that is not
built yet. It fell to the kill height and respawned, over and over until BEGIN ADVENTURE. Placed in the
lobby now, title or not.

## Loading screens: old name, a tip on the slime's face, a bar in the wrong place (2026-11-05)

The four spotlights baked in ARCHER LEGENDS, a bar and a TIP line, and `Config/LoadingScreen`'s boxes
were left from older art, so the live tip was drawn over the enemy and the live bar started mid-way
along the baked one. Codex redrew them (`assets/concepts/blocky/ui/loading/spotlight/rebrand.sh`) with
the new name, an empty bar and no tip, and the boxes are measured off that art.

## "Asset type does not match requested type" for enemy meshes (2026-11-05)

`RoomPreload.enemyContent` handed mesh ids to `PreloadAsync`, which takes a bare id as an image. Each one
logged the warning and fetched nothing. Only images go that way now. Enemy meshes still load on first
sight, which is the same as before this was noticed.

## `SlimeResidue:216` "max must be greater than or equal to min" (2026-11-05)

A low enemy's top can stand under the lowest height a residue cube may start at, and `math.clamp` errors
on that, which lost the hit's spray. Seen in Endless.

## The Gear screen refuses to switch to one class (2026-11-05)

`Shop.classOf` read the saved weapon before the session, so a class saved but not yet held counted as
"already that class" and the switch returned without a word. The session comes first now.

## Players kept taking hits while reading LEAVE THE RUN? (2026-11-05)

MENU's panel did not pause anything. It now holds both sides (`RunPaused.setMenu`, `Remotes.RunMenu`,
`RunSession.anyInMenu`) for at most `CombatTuning.menuHold` seconds, a limit so one player cannot
freeze a shared run by leaving it open; the panel shuts itself then.

## A level's first room hit as hard as its last (2026-11-05)

Enemy health ramped through a level and damage was one flat number. See "Damage ramp" in
`docs/DIFFICULTY.md`.

## Endless's Mossy Glade arena was not the Glade Heart (2026-11-05)

`Balance.Endless.areas[1].arena` said `levelRoom(56)`, "the Glade Heart", but that index stopped being
the Heart when 1-10 became rooms (#442). It is 1-10's last room again, `levelRoom(80)`.

## Testing overnight: Studio stops drawing, and everything looks stuck (2026-11-05)

Unfocused, or with the display asleep, Studio can draw **no frames at all** while server time runs on.
Movement is driven from `RenderStepped`, so the character stands still, nothing shoots, and a room
looks soft-locked. Measure frames before believing a stuck room: count `RenderStepped` for a second
from `execute_luau`. `SetThreadExecutionState` with display-required and returning focus keeps it
drawing. Also, a computer-use click teleports the cursor, and a Roblox button needs `MouseEnter` first:
`mouse_move`, a short wait, then click, or the click is lost and looks like a dead button.

## Glowcaps opened fire on players their spores could never reach (2026-11-07)

`range = 70` against spores that died at 22 studs, so a Glowcap fired rings at the far end of the
room. Range 30 and spores that last 30 studs now (`Balance.spec`, "can hold its distance"). The same
suite run caught three more Bogheart numbers: the Glowcap (120) and Shellback (90) turned slower than
smaller enemies, and Gulp's and the Spore Puff's meshes poked a few hundredths past their hitboxes.

## Areas 3 and 4 paid nothing (2026-11-07)

Neither had a `Config/Economy` entry, so `RunSession.areaPay` paid no coins for kills or clears and
no boss item or gems. Both have one now.


## Dex silhouettes had white parts (2026-11-08)

The tint is pure black, so anything pale was a transparent hole in the art showing the card behind.
82 of the 118 dex pictures were re-uploaded with their enclosed holes filled from the nearest opaque
colour. Pets and enemies are filled solid (the Lanternfin's lure loop stays open); a weapon keeps a
gap of 2% of its area or more, such as the space inside a bow. A picture cut or generated later can
bring holes back: check it as a black shape before uploading.


## Chest opens facing backwards (2026-11-08)

Owner: "the chest faces backwards". All 12 egg and chest models have their front on -Z after import,
and `UI/Reveal`'s camera sits on +Z, so at yaw 0 it saw the backs (6 chests with no lock showing;
turned 180 degrees, all 6 show their lock). `MODEL_FACING` turns them, applied before the wobble so
the wobble's direction on screen does not flip. A slow full spin (0.6 rad/s) also swung the front
away as the chest opened, so it is now a 14 degree rock. A Tripo model imported later may face
another way: look at it in a viewport first.


## Boss health bar stuck on screen in the lobby (2026-11-08)

After leaving a fight for the lobby, OLD TOLL CRAB's bar stayed up over the lobby. `RoomController.toLobby`
never cleared the fight: 8 enemies stayed in `workspace.Enemies`, frozen, and `Fx/BossWatch` still saw a
`Boss` until the next room was built. It has been there since the HUD's exit, and BACK TO LOBBY made it
easy to reach. `toLobby` now runs `clearFight`, the same clear a new room does. Measured after the fix
in the entry's PR: 0 enemies and no bar a moment after leaving.

## Legendary and Mythic glow was faint in the lobby (2026-11-08)

The lobby's brighter daylight washed out a rare pet's aura, so `PetAuras.lobby` strengthens it while
`InLobby` is set. Players hold no weapon in the lobby, so a weapon's glow there is its tile:
`Chunky.tile`'s halo rings are wider and more solid, and a Mythic's ring is thicker.

## The Tripo pets' clips ran backwards

2026-11-08. `assets/models/pet_motions.json` is written with +Z as forward, but a
pet in the game faces -Z and `ModelClip.fit` picks no turn for a single part, so
every lunge went backwards and every nose-up went nose-down. `tools/pet_motions.py`
now gives each clip a half turn. Keep authoring the JSON the way it reads.

## The chest opening copied a video's seven steps (2026-11-08)

A 3D chest now shakes faster and faster, squashes, springs up tall, slams, lights up, sends a ring
along the ground, shoots stars that pop, and leaves rising dust (`Config/Reveal.crate`, `UI/Reveal`).
Padlock blocks, splinters, coins, cracks and burst confetti are gone from it; a chest whose model has
not loaded still plays the old frames. The chests are one mesh, so no lid swings open.

## Lobby screens stuttered or showed untextured models (2026-11-08)

Shop, gear, hatchery and dex pictures and the pet models were only fetched when first drawn.
`Fx/LobbyPreload` fetches them as soon as the player is in the lobby.

## Areas popped in unloaded (2026-11-08)

An area's first level now holds a loading screen until its first room, that room's enemy meshes and
textures, and their NEW ENEMY! cards are fetched (`Run/Party`, `UI/AreaLoading`, `Fx/RoomPreload`),
for at most 20 seconds. A client fetches a mesh only through an instance, so parked rooms now carry
unseen copies of their enemy meshes, dropped by `Arena.build`.

## Chests had no lid to open (2026-11-09)

Each chest was one mesh. Tripo's "Generate in Parts" cannot be told how many parts, so each chest's
lid and body were drawn apart and generated as two models (`assets/concepts/blocky/eggs_chests/two_part/`,
fitted in Blender). `UI/Reveal` swings the lid on its hinge on the slam, and the body has gold in it.

## Lobby screens opened half loaded, with the old chests and eggs (2026-11-09)

`LobbyPreload` only downloaded: pictures were never kept drawn, so each still decoded on its screen's
first open, and the weapons in `WeaponPreview` were never asked for at all (18 of 107 meshes in, 0 of 38
textures, read off a live client). It now holds the pictures in video memory while in the lobby
(`DeviceTiers.warmLobbyImages`) and fetches and draws every pet and weapon preview once. The portal mesh
ids it was handed as pictures only errored. The eggs' and chests' screen pictures are rendered from the
Design models (`assets/ui/reveal/design/`).

## A loading tip told phone players to press SPACE to dash (2026-11-11)

`Config/LoadingTips` named only the keyboard and the controller. The tip now names all three ways
(SPACE, A, the DASH button), and `tests/FirstEgg.spec` fails any tip that names SPACE without a
phone's way to do it.

## CHOOSE YOUR CLASS came up inside the tutorial (2026-11-11, caught in the playtest, never shipped)

The title now waits for the server's `JoinRoute` before it starts (`Main.client`), so for a moment at
join nothing held `RunPaused.beforeArrival()`: the class screen saw a loaded profile and `InLobby`,
opened under the loading screen, and was still up when the tutorial began. `Main.client` now calls
`RunPaused.setTitle(true)` on its first frame, before the wait. Anything that opens "once the player
has arrived" must be held from the first frame, not from when the title is drawn.

## SKIP TUTORIAL fired on a Return or gamepad A meant for something else (2026-11-11)

A `GuiButton` is `Selectable` by default, and when the selected one goes away (the draft's Choose!,
the story's SKIP) Roblox moves the selection to the nearest one left: SKIP TUTORIAL. The next Return
or gamepad A (the dash!) pressed it and the tutorial ended in the lobby. `UI/TutorialSkip` now makes
its button unselectable. Any always-on HUD button that must not be hit by accident needs the same.

## A slanted UIGradient's stripes bunched into the middle of a wide band (2026-11-11)

The tutorial prompt's striped header was one `UIGradient` of hard-edged keypoints, turned 20 degrees.
On a band 790 by 70 all nine stripes sat in the middle ~200 px and the rest was one flat colour: a
turned gradient spans the element's short side, not its width. The stripes are now turned frames in
a `CanvasGroup` (`UI/TutorialPrompts` `layStripes`), which clips turned children to its rounded
corners; a plain frame's `ClipsDescendants` does not clip them. Keep text outside the CanvasGroup.
The ScreenGui must be `ZIndexBehavior.Sibling`: one made with `Instance.new` is `Global`, and there
the stripes were drawn behind the panel, unclipped, sticking out of its top.

## The lobby's coins and gems vanished after the Blacksmith opened (2026-11-11)

The lobby wallet was the Blacksmith screen's own, and `HatchStand.chrome` hid it each time the shop
drew; only a wallet change drew it again. The lobby now has its own pills (`UI/LobbyHud`, from
`StationScreen.onProfile`), shown whenever no station or portal screen is open, and the shop hides
nothing outside itself.

## The station button and the close X were too small for a finger on an upright phone (2026-11-11)

"HATCH EGGS" sat on the 16:9 sheet (~97 x 21 points upright) and the chunky X was 110 sheet pixels
(~39 points; since the re-skin it is drawn in the panel's header, ~24 points). On a touch layout the
station button is now laid out in points, full width and 60 tall (`StationScreen`'s prompt,
`Config/LobbyHud`). The X keeps its drawn size and takes presses over at least 48 points round it
(`Chunky.close`), on every chunky screen.

## Victory showed a purple gem and a different coin from the wallet (2026-11-12)

The game held two coin pictures and two gem pictures: the shop sheet's pair (`ShopAssets`: the wallet,
the run HUD, every chunky screen) and the end screens' own flat coin and purple gem
(`EndScreenAssets`: Victory and Defeat's reward slots, the crate reveal's coin burst, and the kill
coins, which flew to a counter showing the other coin). The Blacksmith store also wrote a gem price
in words ("58 GEMS") beside coin prices drawn with the coin. Owner: "make sure that the coin and
diamond icons are universal across the game". `ShopAssets.coin` and `ShopAssets.gem` are now the
only two (CLAUDE.md rule 15), a gem price is the diamond and the number, and `tools/check.sh` fails
on a coin or gem picture defined anywhere else.

## A NEW ENEMY! card could show over the lobby (2026-11-26)

Seen once in Studio (2026-11-12): after SKIP on the story, a save that had beaten 1-1 reached the lobby
with the Moss Slime's card up under the REWARDS calendar. Nothing stopped an enemy that landed as the
lobby came up (a straggler of a run) from being "met", nor the screen from showing a card sent or still
up then. Now `RunSession.meetEnemy` meets nothing while `InLobby` is set, and `UI/NewEnemyScreen` drops
any card the lobby would show (sent, queued, a `Preview`, or up as `InLobby` turns on), answering the
server's so no run is held.

## A lunge stopped short still played its whole leap (2026-11-26)

`Fx/EnemyRig` fitted the Dash's leap to the bolt's full `LungeTravel`, so a bolt that cover (or a root)
stopped after a stud went on leaping on the spot. The server now sets `LungeStopped` when a bolt ends
short, and `RigClip.dashTime` lands the leap then, running the rest of it over `RigClip.SETTLE`'s share
before the skid (`tests/RigClip.spec`). No enemy has a rig today (the Ember Wilf went on 2026-11-01);
the flag is set on every lunger, the Bramble Boar included.

## The Meteor cast and the staff's casts hid each other (2026-11-26)

The Meteor clip is 1.6 s and the Arcanist casts every 1.4 s, so each next cast cut the Meteor short,
and the Meteor took the cast it came with. `WeaponTiming.specialSpeed` plays it fast enough to end
inside one attack (`CYCLE_SHARE` of the cooldown, as fire clips are), haste included; Point still comes
before the meteor lands (`tests/ClassCards.spec`). The Earthbreaker's slam is timed by the server, so
only the Meteor is fitted (`WeaponTiming.FITTED`).

## Slime residue sank into cover (2026-11-26)

Every cube landed at y = 0, so one thrown over a log, a boulder or the pond sank into it. At the throw,
`Fx/SlimeResidue` now works out where the cube comes to rest (`ResidueSpray.rest`, `tests/ResidueSpray.spec`):
where it would land on the floor, and, if a ray from above finds a top there (the room's floor and cover
boxes in `Workspace.Arena`; the drawn art is not queryable and is sized to its box), whether it is over that
top when it comes down to it. If so it rests on the top; if not it met the cover's side, so it drops there,
beside it. Three things the first Studio check caught: most cubes are thrown at cover taller than they fly
(a 2.8 log, a 3.2 pillar), so the downward ray must start above all cover, not at the cube's peak; a slime
pressed against cover and struck from across it throws from inside the cover, so the throw starts outside
any cover taller than it; and the stepped fall dropped about 0.2 studs below the worked-out arc, landing
short, so cubes now fly the exact arc and land where they reach the floor within the frame. After: 0 of
114 cubes thrown at a 2.8 log sank, 1 of 123 at a 1.5 stump.

## A hopping slime's body reached into cover (2026-11-26)

Measured in Mossy Glade 1-10's rooms 5–10 (the rooms 1–4 sweep of 2026-10-23 had found none): every
hitbox stayed clear of cover, 0.5 to 0.66 studs off, but a slime's drawn body reached up to 0.76 studs in
(Brood Slime, Moss Slime, Baby Slime). `Fx/SlimeHop` draws the body up to a third of a hop ahead of its
hitbox in the lurch, squashed up to 4.55 wide on landing, and a slime pressed against cover faces into it.
The body is now pushed out of every cover box by its own footprint at its turn and squash
(`Util/CoverPush`, `tests/CoverPush.spec`). Second sweep: 10 of about 330,000 body corners touched cover,
by 0.03 studs at most. The art: logs, pillars and stumps are drawn inside their boxes by `KitLayout`;
thicket ferns, packed on a 2.4-stud grid at up to 3.3 studs, reach up to 0.66 studs past theirs (bounding
corners of soft leaves), left as drawn.

## Preloading by id fetched nothing (2026-12-05)

**Symptom** — owner: "make sure everything loads correctly before displaying and there is no missing models
or textures". Pictures and textures came in as they were first drawn, whatever had "preloaded" them.
**Cause** — `ContentProvider:PreloadAsync` loads what an *instance* shows. Handed a bare id as a string it
answers `Failure` for it at once and asks the network for nothing. Every fetch by id did that: `Client/Preload`'s
`fetch`, `fetchAsync` and `await` (the lobby's 428 pictures, the cards, a room's enemy textures, the weapons'
textures, the title art, the story's frames) and five direct calls (class select, the end screens, the egg and
chest textures, the story beats, the loading cover's pets). Only what a warm label kept drawn was ever loaded
early, and the log's "428 pictures in 0.4 s" was the tell nobody read.
**Measured** — Studio, 2026-12-05, 111 pictures the session had not shown, split in two. Half asked for by id:
`Failure` for all 55 in 0.06 s; three seconds later the same 55 on image labels took 1.20 s, `Success`. The
other half, never asked for, on labels: 1.40 s. So the ask by id had fetched nothing.
**Fix** — `Client/Preload` puts each id on an image label of its own that is in no screen, hands those to
`PreloadAsync` and destroys them after (`holders`, `tests/Preload.spec`); the five direct calls go through
it. `tools/check.sh` ("preloads") fails any other `PreloadAsync` call.
**Watch for** — a fetch now really downloads and decodes, off the frame as before. `Preload.await`'s
deadlines (the title's art) now wait on real work.

## A picture or a mesh that failed once stayed missing (2026-12-05)

**Symptom** — the same request. Studio's log held no asset that can never load, but four pictures (two Dex
tiles, two story frames) had failed with `HttpError: NetFail` and stayed blank for that session.
**Cause** — both fetchers asked once. `Client/Preload` marked an id as fetched the moment it was asked for
and never read what `PreloadAsync` reports for each asset; `Server/Util/MeshTemplates` warned and built the
model without that piece.
**Fix** — `Shared/Util/Retry` (`tests/Retry.spec`): the mesh cache tries a mesh three times (0.3 s and 1 s
apart) before leaving it out; the preloader reads each asset's outcome, asks again in the background for
what failed (after 1, 3 and 8 s), and forgets an id that never comes so the next screen to want it asks
afresh. What never loads is warned about with its first id.

## Details lying flush on a model fought with the surface under them (2026-12-05)

**Symptom** — owner: "fix the clipping on everything", flickering patches on models as they move.
**Measured** — a row of plates in Studio from the run camera's 70 studs: flush faces tear; 0.001 studs apart
they are already clean on a desktop. So only faces flush or within a few thousandths matter, and those
flip while a model is posed, since a posed part's size is only rewritten every thousandth of a stud
(`Fx/ModelAnimator`). The same model drawn at Automatic and Precise fidelity, at the editor's quality 3 and
21, looked the same from there: the engine's distance detail is not the cause.
**Fix** — `tools/imports_to_luau.py` `separate_layers`: faces of different looks that face the same way,
overlap and lie closer than 0.004 studs are moved 0.01 apart, by sizing the smaller part (the detail), in
the model's config; faces buried inside the model are ignored. 127 faces on 13 models (Glade Fox, Firefly
Bun, Mosslet, Glimmerhorn, Bramble Boar and eight more).
**Not fixed** — where the detail is inside a joint's merged mesh (`tools/merge_joints.py`) the config cannot
move it: Mossback Snail (35 pairs), Slime Prince (31), Thornwake (51), Glimmerhorn (12), Hootmoss (9),
Firefly Bun (9), Stumpy (5). Those need the pass run on the mesh before merging, and a new upload.
`python -I tools/imports_to_luau.py --verbose` lists them. (Done the same day, and the pass itself
corrected: the next entry.)
**Watch for** — a wider pass (anything within 1% of the model's height) moved 1,080 faces on 37 models and
was thrown away: nothing that far apart flickers. Measure before widening it.

## The layer pass stretched details: the Firefly Bun's pupils grew out of its eyes (2026-12-05)

**Symptom** — found while taking the pass above into the seven merged pets, before any publish: built from
main's config, the Firefly Bun's left pupil stood half its height again out of the top of its eye and the
right eye's rim sat apart from its yellow; drawn close, its lantern's frame was chunky, Thornwake's hairline
ring a band, eye glints stood out of faces. Nothing of it shows from 70 studs, which is where the pass had
been looked at.
**Cause** — three things in `separate_layers`:
1. Its distances were studs at the import's size. A pet is drawn `PET_HEIGHT` (2.4) tall from a design 0.5
   to 1.4 tall, so 2 to 4 times larger: a design's own 0.002 between layers is 0.005 to 0.009 as drawn,
   already five times what was measured clean, yet every such pair counted as close and was moved to 0.01
   (0.02 to 0.04 as drawn), stacks adding up to 0.05 on a pet 0.67 tall.
2. Two plates that meet edge to edge counted as layers. The bun's pupil shares the top edge of its eye:
   strips as wide as the plates are thick (0.008), flush. Setting them apart sized each plate along its own
   length, one on the next, and by the last bit of a float differently on the left eye and the right.
3. "Flush" meant closer than 0.000004, tighter than the design's own arithmetic: the Mossback Snail's moss
   blocks sit 0.00002 apart, so a truly flush pair was left because the larger face was nominally on top.
**Fix** — the pass is in studs as drawn (`drawn_scale`, read from `Fx/PetPreview`'s `PET_HEIGHT`; anything
but a pet is still taken at its import's size); an edge is not a layer (`LAYER_WIDTH`: a shared patch under
2% of the height across, on a part deeper than that behind it; a vein on a leaf or a glint, no deeper than
the limit, still counts); a pair is judged on the design's geometry, not on what earlier moves made of it;
flush is under 0.0005 as drawn (`LAYER_FLUSH`), where the smaller face goes on top. In the configs that
leaves 4 faces moved, all on the Bramble Boar; the other pets' configs are their imports again.
**Merged pets** — `tools/merge_joints.py` `set_apart` runs the same pass on a model's pieces before it merges
them and puts the moves into the vertices, marks the GLB (`extras.layers_set_apart`), and the config pass
then only reports on it. Rebuilt and uploaded again through Open Cloud: Mossback Snail (6 faces), Thornwake
(36, its ring's joints), Glimmerhorn (2), Firefly Bun (5), Stumpy (6); the furthest any vertex moved is
0.006 studs at the import's size. Slime Prince and Hootmoss needed nothing: their layers are 0.006 or more
apart as drawn.
**Measured** — offline, each rebuilt GLB against its design from five sides: under 0.7% of its pixels differ.
In Studio, each pet built from main's config beside the new one, close and from the run camera's 70 studs:
the same, but for the Firefly Bun, whose eyes are its sheet's again.
**What `zfight.py` still lists, and why it stays** — that tool has no idea of what can be seen. Sorted (share
of each model's surface): faces inside the model, the backs of plates sunk in a body (Mossback Snail 2.2%,
Hootmoss 2.2%, Stumpy 3.7%, Firefly Bun 0.5%); edges (Firefly Bun 0.16%); and Stumpy's underside (0.9%: the
bottoms of its skirt band and body core are flush, in the open, facing down, and the pass's one-point test
for "inside" lands in a leg). Flush, in the open, wide enough and not facing down: none on any of the seven
(it was 0.06% on the snail and 0.05% on Thornwake). Left by the rule, a larger face a hair in front of a
smaller one: five pairs on the snail (0.0012 to 0.0035 apart as drawn) and the Hootmoss's eye backs (0.0013
behind its face disc), all past what was measured clean.
**Watch for** — judge a pass like this close up, old beside new, not only from the run camera. A change to
`PET_HEIGHT` changes which layers count: regenerate. A merged model built again by `merge_joints.py` has to
be uploaded again (its GLB changes). The tools that drew and counted all this are in the notes folder of
session `local_fba43928` (`merged-pet-layers/`).

## Pets walked inside the player (2026-12-05)

**Symptom** — owner: "fix the clipping on everything", then "it happens when i move". A close recording of
the Glade Fox at heel in the lobby showed its head and ears in the player's legs as they walked.
**Cause** — every pet followed at one place, 2.5 studs behind (2.8 apart in a row), whatever its size. A pet
is scaled to its height, 2.4 studs, not its length: the fox is 3.3 studs long, so its front stood 0.84 studs
from the player's middle. Measured off `Config/PetModels`, 14 of 53 pets had their front within a stud of
the player's middle and 16 are wider than the 2.8 between pets.
**Fix** — `Shared/Util/PetRows` (`tests/PetRows.spec`): a small pet stands where it did; a longer one stands
back until its front is 1.3 studs behind the player's middle, a wider one takes a wider place in the row,
and a second row starts behind the first row's longest back. `Fx/PetPreview` reads each pet's front, back
and width off its scaled model.
**Measured** — the fox, 404 frames of walking all four ways in the lobby: no part nearer than 1.68 studs to
the player's middle.
**Not changed** — `Combat/PetShots.HEEL`, where the server measures a pet's shots from, stays 2.5 back: a
long pet's front is about there. A pet still runs into enemies to attack, and a pet's own clip can still
swing its tail through its body; those are the designs' clips.
**How it was found** — nothing flickers with the camera still, and a recording with the camera's slide
taken out showed only the player and the pet changing (`motion_flicker.py` in the notes folder). A camera
bound after the game's own (`BindToRenderStep` past `Last`), riding with the pet, shows it large while it
follows. Studio must be in front or the recording has no 3D.

## On a phone the outer arena slid over the room as the camera followed (2026-12-05)

**Symptom** — owner, on a real phone: "the outer arenas and inner arena models are clipping when the camera
follows the player"; asked what it looks like: pieces slide through each other, the outer arena's trees,
rocks and cliffs moving over the room's walls and props.
**Cause** — perspective, not the models. The top of anything tall is drawn away from the point under the
camera by `height / (camera height - height)` of its distance from there, so as the camera travels the room
a tree's crown slides against the ground by the camera's travel times that (`CameraFit.slide`). A computer
shows the whole room and its camera hardly moves. A phone's camera travels: 28 studs upright (following 14
either way, 99 studs up), and about 48 studs held sideways from only 38 studs up. A 15-stud tree's crown
slid 5 studs upright and 31 studs sideways, and anything taller than 38 studs stood over the lens.
**Fix** — `CameraFit.lens`, `Balance.Camera.touch`: on a touch screen the camera sits at least 110 studs
from its focus (about where an upright phone's already sat, so nothing is drawn from further than phones
always drew it) and the lens narrows until the same floor fills the screen: 35 degrees upright, 15.5
sideways, where every screen had 40. And `longViewFollow` 14 to 8: the whole room is in view on an
upright phone, and 16 studs of travel is what a wide screen's camera does. A computer's camera is untouched.
**Measured** — Studio's device simulator, iPhone 17 Pro, the player walked up the room and back, a point 15
studs over the foot of the east wall against that foot: upright the camera travelled 16 studs and the top
slid 2.64 studs; sideways 40.7 studs and 6.76 (the camera at 101 studs up, where it was 38).
`tests/CameraFit.spec` holds the framing unchanged and the slide under 60% upright and 35% sideways of what
it was; `tests/ArenaMargin.spec` runs its prompts and cards through the same lens.
**Not checked** — on a real phone. The simulator draws with this computer's graphics: how far shadows and
small details hold at 110 studs on a phone held sideways (it drew them from 41) is the owner's to look at.
**How it was found** — nothing showed until Studio was given a phone's shape: on a wide screen the camera
moved a pixel a frame. `StudioDeviceSimulatorService` (the `rbx-device-simulator-lua` skill) sets a real
phone and its orientation from `execute_luau` in Edit before Play; the keyboard does not walk the player
there, so a probe moves the root along the room. The two things that would have saved a day: asking what
"clipping" looks like with pictures in words, and on what device.

## Things were shown before they had loaded: the screen-by-screen check (2026-12-05)

**Seen** — the owner: "make sure everything loads correctly before displaying and there is no missing
models or textures". The fetch layer was fixed the same day (the two entries "Preloading by id fetched
nothing" and "A picture or a mesh that failed once stayed missing"); this is the check of each screen
against it: what it shows, who fetches that, and what holds the screen until it is in.

**What was checked, and what was found:**

| Where | Shows | Before | Now |
|---|---|---|---|
| Join | the cover, the title's one glow, the story's 80 frames | the title waits for its glow and music, the story warms its frames | unchanged, fine |
| Arriving in the lobby (join, or back from a run) | the lobby's 8,283 instances, the HUD and bar, every screen built at start | the cover lifted on arrival; the palace, portals and bar filled in over about 5 s | the cover holds until the lobby's models, the screens built so far and its first 36 pictures are fetched (`Fx/LobbyPreload.await`, 12 s at most) |
| Title to lobby (BEGIN ADVENTURE) | the same | faded straight onto the lobby | fades onto the loading cover if the lobby is not in yet (`AreaLoading.lobby`, 10 s at most); nearly always it is |
| Lobby screens: Shop, Hatchery, Gear, Dex, Rewards, badges, portal and area screens, store, party, settings | about 520 pictures | fetched in the background from arrival, but **seven config modules were in no list** (about 45 pictures: the bar's gift and invite, boss badges, store passes, trails, boss icons on the portal screens, the pets' aura, the lobby's sky and pad pulse); a screen opened in the first seconds had blanks | all in the list (`Util/PreloadLists`), fetched in order of need; a panel opened before its own pictures are in stays out of sight until they are (`Chunky.hold`, inside `Chunky.pop` and every station screen's open; 1.5 s at most) |
| Gear's 3D portrait | the player's avatar, weapon and pets | they are already drawn in the lobby | fine |
| Egg and chest reveals | 24 meshes and textures, the prize's picture | meshes asked for once at start; one failure left a flat picture for the visit | asked again on failure (`Retry`) |
| A level's start | the room, its enemies, pets, weapons, the run's HUD | **only an area's first level held the loading screen** for its room; 1-2 to 1-10, the tutorial, Endless and NEXT LEVEL showed the room as it loaded. A waves level sent ahead its arena's own roster, not its waves' enemies. Pets, the weapon in hand and the HUD were never waited for | every level holds (`Run/Party.loadArea`, `RoomController.beforeNext`); a waves level's room brings every wave's enemies and Endless its first arena's (`StageAssets.firstRoom`); the hold also fetches every character, this player's pets and the screens built so far (`UI/AreaLoading`) |
| Later rooms | the next room and its enemies | sent ahead mid-fight and fetched (`Fx/RoomPreload`) | unchanged, fine |
| NEW ENEMY!, boss banner and music, cards, end screens, story beats | their pictures | each has its own preloader | unchanged, fine |
| A card's or pet's effect model | 40 models the server builds for clients to copy | fetched the first time one was copied, so a session's first Meteor or pet shot was drawn late | fetched as they arrive (`RoomPreload.watchEffects`) |
| A run's own server | coins, drops and chests on its end screen | the lobby's list is never fetched there, so those were first fetched as drawn | the list trickles in behind the run, 24 at a time, from 8 s after the first room |

**Measured** — Studio, 2026-12-05, each in a fresh Play:
- Lobby arrival: the lobby and 56 screens in 4.1 s, the first 36 pictures in 4.6 s, the cover lifted 4.7 s
  after arrival, the other 428 pictures in by 5.8 s. Holding for all of them was tried first and took 9.5 s,
  which is why the hold is the first frame's only. All at once, the first 36 waited 5.6 s behind 251
  preview models; asked in order they do not.
- A panel popped with a picture never fetched: out of sight for 0.33 s, then popped; with its pictures in,
  not held at all.
- Level starts, everything cached: 1-2 from the lobby, cover up 0.13 s, room in 0.54 s, cover lifted
  0.95 s. 1-5 (waves): 1.12 s, with Brood Slime, Baby Slime, Spitter and Charger sent ahead. Endless:
  1.73 s, 78 enemy meshes sent ahead (it sent none). NEXT LEVEL from 1-2's Victory to 1-3: 0.90 s, and a
  second press during the hold started nothing twice.
- `ContentProvider:GetAssetFetchStatus` says Success for a fetched picture and None for one never asked
  for; `Preload.pending` reads it, so a hold costs nothing when there is nothing to wait for.
- Asking `PreloadAsync` about 600 warm labels again takes 2 s even with all of them in; the holds leave
  the warm sets out (`Preload.screens`).
- In-Roblox suite 1570/1570.

**Held by** — `tests/PreloadLists.spec` walks every module in `Config` and fails on a picture that is in no
preload list (a new config module either joins the lobby's list or names its preloader);
`tests/StageAssets.spec` holds that a stage's first room brings every enemy met before the next room is
sent.

**Not checked** — on a real phone, or on a slow network: Studio has every asset on this computer's disk,
so the waits above are the least they can be. The lobby's hold is 12 s at most and a panel's 1.5 s; past
those a slow picture still comes in after its screen. Not held for: the 251 preview models (other players'
pets and weapons at Gear are not shown), thumbnails of other players, and Endless's later arenas, which
are built at the floor that changes area.

## A free chest for liking, favouriting and joining the community (2026-12-07)

**Asked** — the owner: "make sure that i have a free chest that gives double luck for the next 10 eggs and
chests and 5000 coins and 100 gems for liking, favoriting, and joining the community as well".

**What was there** — Roblox's favourite prompt once ever after a boss win, with no reward (2026-11-18), a
like goal that opens codes (`Data/LikeGoal`), and nothing for a community: the owner's account owns none.

**Built** — the FREE CHEST, first banner on the STORE until it is opened, once a player (`Config/FreeChest`,
`Util/FreeChestRules`, `Data/FreeChest`, `UI/FreeChestSteps`, `UI/RobuxStore`; `docs/ROBUX-STORE.md` has
the table of what Roblox lets a game check). It gives 5,000 coins, 100 gems and 10 lucky opens. A lucky
open (`Util/LuckRules`, `Data/Luck`, save version 39) doubles the Legendary and Mythic chances of the next
egg or chest left to chance, bought or free, and the odds on screen are the next open's.

**Switched off as shipped** — `communityId = 0`, so the chest is not in the game. It goes on when the owner
has a community and its id is put there.

**Seen in Studio Play** (2026-12-07, with a community the test account is in put in the config for the one
Play, then taken out): the banner over DEALS with LIKE THE GAME, FAVORITE, JOINED and a grey OPEN; OPEN
before a favourite answers FAVORITE THE GAME FIRST; the favourite step turns to FAVORITED; OPEN then gives
+5,000 coins, +100 gems and 10 lucky opens, shows FREE CHEST!, and the banner goes; three more presses
give nothing; 3 eggs, 3 chests, 3 eggs, 3 chests and 1 egg take the count 10, 7, 4, 1, 0, 0; the Hatchery
at 7 left reads "2x LUCK: 7 LEFT" with the Mythic at 2.000% and each Legendary at 3.500%, and the
Blacksmith the same words with its Mythic at 2.041% (twice its 1.020%). In-Roblox suite 1673/1673.

**Held by** — `tests/FreeChestRules.spec` (off with no community, once, a favourite and a member and
nothing less), `tests/LuckRules.spec` (the count, the doubling of every egg's and every chest's lucky
share with the odds still adding up, a roll that is a Mythic only when lucky), `tests/StoreLayout.spec`
(the banner on the strip at both shapes), `tests/SaveSchema.spec` (version 39).

**Not checked** — Roblox's two prompts themselves: the favourite step was made by sending what the prompt
sends when accepted, and JOINED was read from a community the account was already in, so neither prompt
was opened. A phone. A player who is not in the community (the server's refusal is held by the spec, not
seen). The reveal after a lucky open still prints each prize's ordinary chance.
