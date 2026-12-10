# Performance: what every model and room costs

Measured 2026-10-25 for the owner's ask that the game run smoothly on mobile,
console and PC with no visible loss of quality or animation. How to take
these numbers again is at the end.

## In short

- **The models are already lean.** Weapons and arena kits are merged to 1–4
  parts each; the kit pieces have only 4–7% of their triangles buried
  inside other blocks and the Bramble Hedge none. Nothing in them is worth a
  re-import.
- **The engine already batches well.** A Thornwood room draws 125–180k
  triangles in 145–270 draw calls, about 2.5–3 ms of GPU on the test PC; six
  clip-driven enemies (174 parts) cost 23 draws between them.
- **The biggest cost was the client's script time, almost all of it in
  `Fx/ModelAnimator`**, which poses every clip-driven enemy, boss, pet and
  effect each frame. It is now **1.9x faster** (2.74 → 1.46 ms a frame for
  20 Thornwood enemies), with every part posed within 0.000004 studs of
  before. Pickups and the target ring stopped reading attributes and
  resizing parts every frame. No model changed, so nothing needs a
  re-import.
- What is left costs either a re-import or something visible, so each one
  is the owner's call: see [Options](#options-the-owner-decides).
- **Loading (2026-11-29):** a run's own server fetched all 3,228 meshes and
  built the lobby before its first room; it now fetches its stage's (22 for
  1-1) and builds no lobby, the lobby's server lets players in before the
  rest is fetched, and the place file is 4.8 MB, down from 14.4. See
  [Loading only what is needed](#loading-only-what-is-needed-2026-11-29).

## Client frame time

Thornwood room 7 in the sandbox, with 20 clip-driven enemies on top (four of
each Thornwood enemy, each playing a looping clip, 644 parts), on the test
PC. Studio holds 60 fps either way, so what is compared is the work a frame
takes: the script profiler's client script time (only comparable between
these runs, not milliseconds) and the render stats.

| Tier | Code | All client scripts | `ModelAnimator` | Raw part moves | Triangles | Draws | GPU ms |
|---|---|---:|---:|---:|---:|---:|---:|
| High | before | 1.12 | 0.81 | 0.48 | 144k | 137 | 2.5 |
| High | after | 0.65–0.92 | 0.46–0.64 | 0.30 (one batch) | 148–171k | 150–246 | 2.0–2.8 |
| Low | before | 1.27 | 1.06 | 0.59 | 168k | 218 | 2.6 |
| Low | after | 0.84 | 0.62 | 0.30 (one batch) | 161k | 202 | 2.6 |

The profiler's run-to-run noise is about a third (`ForestAmbience` alone
swings between 0.06 and 0.13), so the animator was also timed directly, old
against new, posing the same 20 clones:

| `ModelAnimator`, 20 Thornwood enemies (644 parts) | ms a frame |
|---|---:|
| before | 2.74 |
| after | **1.46** (1.88x faster) |
| largest difference in any part's place, turn or size | 0.0000038 studs |

A phone runs Luau several times slower than the test PC, so in a busy room
this is several milliseconds of a 16.7 ms frame back.

## Rooms

What a room draws, measured in Studio a few seconds after it starts (High
tier). These are the same before and after: the change is in script time,
not in what is drawn.

| Room | Triangles | Draws | GPU ms | Render thread ms | Arena parts (meshes) | Enemies (parts) |
|---|---:|---:|---:|---:|---:|---:|
| Mossy Glade 1 | 146k | 145 | 2.7 | 2.8 | 562 (366) | 0 |
| Mossy Glade 3 | 161k | 151 | 2.5 | 3.3 | 560 (368) | 2 |
| Mossy Glade 6 | 155k | 152 | 2.5 | 3.1 | 558 (366) | 4 |
| Mossy Glade 10, King Bloblin | 160k | 201 | 2.6 | 3.5 | 554 (362) | 1 (73) |
| Thornwood 1 | 125k | 145 | 2.5 | 3.0 | 540 (284) | 0 |
| Thornwood 7 | 155k | 190 | 2.8 | 3.1 | 538 (286) | 2 (76) |
| Thornwood 15 | 144k | 175 | 2.5 | 3.2 | 533 (285) | 0 |
| Thornwood 25 | 179k | 268 | 2.9 | 3.3 | 529 (285) | 6 (212) |
| Thornwood 33 | 164k | 229 | 3.1 | 3.4 | 536 (284) | 4 (150) |
| Thornwood 40, Broodmother | 150k | 384 | 2.8 | 3.1 | 538 (286) | 1 (120) |

Where a Thornwood room's frame goes (room 7, each group hidden in turn):

| Group | Parts | Triangles | Draws |
|---|---:|---:|---:|
| Outer forest (`GladeForest`, every tree its own mesh) | 224 | 63,600 | 100 |
| Walls (Bramble Hedge v2, 2,364 triangles each) | 16 | 33,400 | 2 |
| Enemies (6) | 174 | 22,300 | 23 |
| The player and the weapon in hand | 22 | 15,200 | 8 |
| Fallen logs | 4 | 9,800 | 1 |
| Floor patches | 230 | 2,800 | 0 (batched) |

## Models

### Clip-driven models (enemies, bosses, pets, effects)

Imported with Merge Meshes off, so each GLB primitive is a MeshPart, and each
is posed every frame by `Fx/ModelAnimator`. "If merged" is how many parts
would remain if every primitive riding the same animated joint with the same
kind of material were one mesh (`tools/glb_stats.py`); that needs a
re-import, see the options.

| Kind | Model | Triangles | Parts in game | Animated joints | Clips | If merged |
|---|---|---:|---:|---:|---:|---:|
| boss | Broodmother | 11,536 | 119 | 38 | 12 | 38 |
| boss | King Bloblin | 11,172 | 72 | 29 | 22 | 33 |
| enemy | Bramble Sow | 9,520 | 37 | 17 | 6 | 16 |
| enemy | Bramble Boar | 8,760 | 36 | 12 | 5 | 12 |
| enemy | Bramble Lurker | 8,580 | 29 | 35 | 5 | 8 |
| enemy | Thornling | 704 | 27 | 25 | 5 | 18 |
| enemy | Burr Thistle | 2,336 | 22 | 5 | 4 | 6 |
| pet | Glimmerhorn | 11,356 | 348 | 65 | 5 | 64 |
| pet | Slime Prince | 3,462 | 148 | 48 | 5 | 49 |
| pet | Mossback Snail | 8,160 | 137 | 11 | 5 | 10 |
| pet | Glade Fox | 4,720 | 80 | 13 | 5 | 12 |
| pet | Stumpy | 4,080 | 68 | 8 | 5 | 7 |
| pet | Ember Wilf | 2,160 | 66 | 37 | 4 | 36 |
| pet | Firefly Bun | 3,964 | 59 | 12 | 4 | 18 |
| pet | Hootmoss | 3,102 | 58 | 15 | 5 | 15 |
| pet | Fern Frog | 5,128 | 50 | 8 | 4 | 7 |
| pet | Toadstool Tot | 1,284 | 39 | 7 | 5 | 6 |
| pet | Mosslet | 1,404 | 21 | 5 | 4 | 5 |
| pet | Babacorn | 476 | 14 | 5 | 5 | 4 |
| effects | 40 upgrade and pet effects | 84–3,364 each | 1–33 each | 0–20 | 0–3 | 1–20 |

All 59 together: 149,613 triangles in 1,819 parts, 621 if merged.

### Static models

| Model | Triangles | Parts | Notes |
|---|---:|---:|---|
| Mossy Glade kit (9 pieces) | 5,018 | 9 | 7% buried faces |
| Thornwood kit (5 pieces) | 5,032 | 5 | 4% buried faces |
| Bramble Hedge v2 | 2,364 | 1 | no buried faces; 16 per room |
| Mossy Glade outer forest (`GladeForest`) | 92,522 | 7 chunks (was 252 meshes) | merged 2026-11-27, see below |
| Weapons and skins (35 imports) | 154–4,252 each, 51k in all | 1–5 each | one in hand at a time |
| Round enemies (Moss, Brood, Baby Slime, Splitter Spitter, Ember Wilf) | 3,347–7,515 each | 1–3 each | already merged |

## What changed (no re-import)

- `Shared/Util/ModelClip`: a joint whose whole chain carries no scale is
  posed with Roblox's native CFrames (`deltasInto`, `placeRigid`) instead of
  3x3 tables; a joint that scales keeps the exact affine maths. Only joints
  that carry a part, or lead to one, are posed (a Bramble Lurker poses 9 of
  its 37). Sampling a clip writes into a reused table instead of making three
  per key. `tests/ModelClip.spec` checks every part of every model and clip,
  and a stretched chain, lands where the old maths put it.
- `Fx/ModelAnimator`: every model's parts move in one `BulkMoveTo` a frame.
- `Fx/PickupFx`: each crystal and heart reads its parts once when it drops;
  a frame moves them all in one batch and resizes only while one shrinks
  (sizes were rewritten every frame while they bobbed).
- `Fx/CombatMarkers`: the target ring keeps its segments' angles in a
  table and moves them in one batch.
- `client/Device`: in Studio, the Workspace attribute `DevTier` ("Low",
  "Medium", "High") plays as that tier, so a phone's budgets can be measured.
- `Fx/ProjectileRenderer` and `Fx/SlimeHop`: every live shot, and every
  slime's pieces and shadow, move in one batch a frame.
- `Fx/BroodWheelFx` (the Broodmother's Web Walker, 225 tiles): the web's
  145 tiles were recoloured and re-faded every frame; now only when the
  look changes (the warning's pulse, the fade), so a spin writes none of
  them. The 80 arm tiles move in one batch and keep whether they are inside
  the room in a table instead of an attribute set and read every frame.

## Options the owner decides

1. **Merge clip-driven models' parts per joint (re-import).** Started
   2026-11-27 (the owner's pick): 11 models done, see
   [Merged per joint](#merged-per-joint-2026-11-27).
2. **Merge the outer forest into a few chunks.** Done 2026-11-27 (the
   owner's pick): see [The outer forest in chunks](#the-outer-forest-in-chunks-2026-11-27).
3. **Shadows off on the Low tier.** Done 2026-11-27 (the owner's pick):
   see [Shadows on the Low tier](#shadows-on-the-low-tier-2026-11-27).
4. **Clean out `ServerStorage.Imports`.** Done 2026-11-27 (the owner's
   pick): see [The place without its imports](#the-place-without-its-imports-2026-11-27).

## The place without its imports (2026-11-27)

`ServerStorage.Imports` held every Studio import once its ids were dumped:
319 models, 47,280 instances, read by nothing in the game (only the dump
scripts in `tools/studio`, for an import not yet dumped). Every server
loaded it. It is saved as `assets/imports/2026-11-27.rbxm` (checked by
loading it back: all 47,280 instances alike in class, path, mesh, texture,
size, colour, material and place) and deleted from the place.

Serialized size (`SerializationService`, every saved service's children,
Edit, on the test PC):

| | Place | `ServerStorage` |
|---|---:|---:|
| Before | 24.32 MB | 13.86 MB |
| After | **15.16 MB** (−38%) | 4.70 MB |

What else was big in the place, left alone then: `ServerStorage.RBX_ANIMSAVES`
(3.65 MB, 260,259 instances: the Animation Editor's saves) and about 107
models other sessions left in the Edit Workspace (`TripoImports`, render
rigs, weapon and pet-effect previews, 6.58 MB), which `Server/Util/WorldSweep`
destroys at every server start but which still shipped in the file. Both
were saved to `assets/place/` and removed on 2026-11-29
([Loading only what is needed](#loading-only-what-is-needed-2026-11-29)).

## Shadows on the Low tier (2026-11-27)

`DeviceTiers.enableShadows` existed but nothing read it, so the sun cast
shadows on every device. Now `Main.client` turns its own copy of
`Lighting.GlobalShadows` off on the Low tier only (a touch-only screen whose
short side is under 700 pixels: a phone) and keeps it off; Medium (tablets,
consoles) and High keep shadows, so only phones look different: no shadow
under the player, the enemies, the trees or the walls. Roblox's own graphics
quality already drops shadows on its lowest levels, so a weak phone on
automatic quality looked like this before.

Checked in a Studio Play with `DevTier` "Low": the client's
`GlobalShadows` is off from the start and turned straight back off when
forced on; the server's stays on. **Not measured yet:** what the shadow pass
costs a frame. That needs Studio drawing on screen, and on 2026-11-27 it was
minimized for the whole session. To take it: `DevTier` "Low", Play, and
`tools/studio/perf_room.luau` once with `Lighting.GlobalShadows` forced on
and once as the tier leaves it, same room (the shadow pass does not show in
`RenderBreakdown`'s draws, so compare GPU and render-thread ms).

## The outer forest in chunks (2026-11-27)

Every tree of an area's outer forest (the scenery past the walls) was its
own mesh, 72 to 304 of them, none alike, so none could share a draw.
`tools/forest_chunks.py` merges each forest by how Arena draws it (plain,
matte, each glow tint) and by place into chunks of at most 19,000
triangles, uploaded as meshes; `Config/ForestChunks` puts them in the
rooms in place of the per-tree layout. The trees inside the walls are
untouched. Checked in Studio: each chunk's mesh holds the triangles its
layout says (92,522, 167,150, 43,788 and 35,880 a forest), at its config's
size within 0.001 studs, and the chunks fill the same box as the trees did.
`Fx/ForestAmbience` takes its crowns (what lives on the canopy sits on them) from the
chunks' layout, since there are no crown parts left to read. The outer
trees can no longer sway one by one, which the owner accepted.

| Forest | Meshes before | After | Triangles |
|---|---:|---:|---:|
| Mossy Glade (`GladeForest`) | 252 | 7 | 92,522 |
| Thornwood | 248 | 12 | 167,150 |
| Drowned Village | 72 | 4 | 43,788 |
| Bogheart Caverns | 304 | 6 | 35,880 |

What a room draws of its forest, from the game camera's own view
(`Camera/TopDownCamera`, the focus at five places along the room): the
engine skips a part whose box is wholly outside the view, so a tree out of
sight cost nothing, but a chunk is drawn whole if any of it shows.

| Forest | Screen | Draws, per tree → chunks | Triangles, per tree → chunks |
|---|---|---:|---:|
| Mossy Glade | PC 1920 x 1080 | 93–100 → 7 | 59–60k → 93k |
| Mossy Glade | phone sideways | 39–46 → 6–7 | 30–49k → 76–93k |
| Mossy Glade | phone upright | 33–45 → 7 | 47–49k → 93k |
| Thornwood | PC | 119–125 → 12 | 152k → 167k |
| Thornwood | phone sideways | 51–79 → 8–12 | 71–147k → 101–167k |
| Thornwood | phone upright | 61–64 → 12 | 129–131k → 167k |
| Drowned Village | PC | 33–38 → 4 | 33–36k → 44k |
| Drowned Village | phones | 18–24 → 4 | 20–30k → 44k |
| Bogheart Caverns | PC | 83–93 → 6 | 26–27k → 36k |
| Bogheart Caverns | phones | 29–46 → 6 | 13–23k → 36k |

The glade's PC figures match what Studio drew on 2026-10-25 (100 draws,
about 64k triangles, above). So a room makes 30–120 fewer draws and
draws up to about 45k more triangles. **Not measured:** the GPU and
render-thread time with Studio drawing (it was minimized for the whole
session); take them with `tools/studio/perf_room.luau` on main against
the commit before this one. If triangles turn out to cost a phone more
than the draws saved, smaller chunks (`MAX_TRIS` in the tool) trade some
draws back for culling, and removing a forest's entry from
`Config/ForestChunks` draws it per tree again.

## Merged per joint (2026-11-27)

`tools/merge_joints.py` makes every primitive that rides the same joint
and wears the same GLB material one mesh, in its joint's frame, so the
animator poses one part where it posed several. It merges by material, not
by vertex colour as the table above assumed (621 parts): `EnemyModel`'s
tints and hit flashes recolour whole parts, which vertex colours on a white
part would not follow. Kept apart: eyes, any part the code finds by name, a
textured part, a part resting at zero size, and a joint's pieces whose
merged box would drift from the true shape when a clip shears it (see the
tool). The merged GLBs were uploaded through Open Cloud, read back in
Studio (`tools/studio/dump_assets.luau`, `tools/assets_to_imports.py`) and
the configs regenerated. Since 2026-12-05 the tool also sets apart layers
that lie in one plane, in the mesh, before it merges (`set_apart`, the
config's own layer pass: `docs/FIXES.md`); five of the pets below were
rebuilt and uploaded again for it, with the same part counts.

| Model | Parts before | After | Worst distance from the true pose, before / after (studs) |
|---|---:|---:|---|
| Glimmerhorn (pet) | 348 | 180 | 0.0001 / 0.0000 |
| Thornwake (pet) | 228 | 83 | 0.0000 / 0.0000 |
| Slime Prince (pet) | 148 | 77 | 0.0098 / 0.0102 |
| Mossback Snail (pet) | 137 | 21 | 0.0000 / 0.0000 |
| Cave Cricket (pet) | 72 | 28 | 0.0000 / 0.0000 |
| Stumpy (pet) | 68 | 21 | 0.0152 / 0.0184 |
| Firefly Bun (pet) | 59 | 30 | 0.0000 / 0.0000 |
| Hootmoss (pet) | 58 | 40 | 0.0025 / 0.0027 |
| Fern Frog (pet) | 50 | 44 | 0.0208 / 0.0078 |
| Toadstool Tot (pet) | 39 | 16 | 0.0019 / 0.0019 |
| Bramble Lurker (enemy) | 29 | 20 | 0.0306 / 0.0306 |
| **11 models** | **1,236** | **560** | |

Checked in Studio against the old models (main): the same triangles at
rest, every one in the same place and colour, and posed the way
`Fx/ModelAnimator` poses them at 21 moments of every clip against each
triangle moved exactly by its joint (a part can only be turned and sized
along its own axes, so a clip that shears a joint leaves every model a
little off that, before as after). Hitboxes are not the model's, so they
are unchanged.

`Fx/ModelAnimator` posing two of each of the 11 every frame (plain parts at
the models' sizes, so only the posing is timed; Edit, test PC, two runs):

| | Parts | ms a frame |
|---|---:|---:|
| Before | 2,472 | 7.77–7.79 |
| After | 1,120 | 4.25–4.34 (1.8x faster) |

Left for later:
- **Glade Fox** stays as it was: its tail shears in Attack, and the old
  import's pieces happen to sit on the model's own axes, which that squash
  leaves square (0.009 studs off); a merged or newly imported piece would
  sit 0.084 off.
- **Enemies and bosses with nothing to merge per material**: Bramble Boar,
  Bramble Sow, Burr Thistle, King Bloblin, Broodmother. Fewer parts there
  need vertex colours, which `EnemyModel`'s tints and flashes cannot use
  yet.
- **Small gains, skipped**: Babacorn 14 → 13, Mosslet 21 → 17, Thornling
  27 → 24.
- **Area 5's models**: merged as they came in (#700, 2026-11-28): Harpy
  59 → 29, Storm Roc 41 → 29, Gust Shaman 60 → 48, and the pets (Woolly
  Alpaca 187 → 45, Zephyr Whale 138 → 25, Flagtail Panda 72 → 22, Gale
  Glider 71 → 30, Whistle Marmot 36 → 27, Cliff Puffin 21 → 15). Cliff Goat
  (39 → 37), the Rocling (22 → 19) and the Tempest Roc (nothing) stay whole.
- **The 40 upgrade and pet effects** (1–33 parts each): not looked at.

## Loading only what is needed (2026-11-29)

Owner: "i need you to compress everything and only load in necessary items
so everything runs and loads faster". Every run is a trip to a fresh server
of this same place (`Run/Party`), so what a server does at boot and what a
client is handed at join are paid on every portal, not once a session.

**What was found.** Every server, the lobby's or a run's, fetched all 3,228
of the game's meshes before it let anyone in (every pet 1,684, every enemy
674, the effects 582, every weapon and skin 159, six areas' arenas 96, the
lobby 33) and built the lobby (8,267 instances). A run's client was handed
that lobby and every pet, weapon and effect model, and then loaded the
lobby's 428 pictures and drew its 251 models while its first room was
trying to load, because a run's server says `InLobby` until its run starts.
The place file itself carried 9.5 MB that nothing reads.

**What changed** (nothing drawn or heard differently):

- `Util/MeshTemplates` is one cache for the whole server: a mesh is fetched
  once, a second caller waits on the first's fetch, and what is asked for
  first comes first.
- **A run's own server** builds no lobby and waits for nothing at boot.
  `Run/StageAssets` fetches its stage's arena and enemies (every room's and
  wave's roster, with what they split into and summon), its party's pets and
  the pieces those pets strike with, then starts the room. A hand fetches
  its own weapon (`HeldWeapon.equip`). The cards' effects and the other
  stages' enemies and arenas (for NEXT LEVEL) follow once the first room is
  under way. Every pet, every weapon preview and the lobby are built there
  only if the trip back fails (`Party.standIn`); the travel screen covers
  the wait for that trip (`Party.LEAVING`, `first/Loading`).
- **The lobby's server** builds the lobby and lets players in; the pets,
  weapons, effects, enemies and arenas come in the background. A run played
  in place (Studio, a tutorial that could not travel) waits for its own
  stage's the same way.
- **The client** does not load the lobby on a run's server
  (`Fx/LobbyPreload`, the Workspace's `RunServer`). In the lobby the sounds
  only a fight plays (206 of 248: `fx_`, `pet_`, `enemy_`, `boss_`) are made
  20 seconds after the menus', shops' and footsteps', sooner if a run
  starts (`Fx/SoundFx`); the class's 75 card pictures are fetched there but
  kept drawn only while a run is on (`UI/Cards/CardPreload`).
- **The place**: the Animation Editor's saves (`ServerStorage.RBX_ANIMSAVES`,
  260,260 instances) and the 105 models left saved in the Workspace (which
  `WorldSweep` destroyed at every boot) are kept in `assets/place/` and
  deleted from the place; three folders no code reads
  (`HatcheryPetIcons`, `WeaponChestIcons`, `ImportedPetTemplates`, 991
  instances) moved from ReplicatedStorage, where every client was sent
  them, to ServerStorage. Both files were loaded back and compared with the
  place, instance by instance, before anything was deleted. No code change
  carries this part: it went live with the owner's publish of version 1242
  (2026-11-30 01:57 UTC).

Measured in Studio on the test PC, main `ba7b4635` against this change. Studio
keeps content cached and its server is the same machine, so these are
floors: a live server starts with nothing cached, and a phone is slower.

| | Before | After |
|---|---:|---:|
| Lobby server: start to players let in | 3.6–4.8 s | 1.1–2.1 s |
| Join to the title (loading screen lifts) | 4.65 s | 2.28 s |
| Join to standing in the lobby (`SkipIntro`) | 3.79 s | 1.97 s |
| A run's server: start to first room live (1-1) | 4.5–5.7 s (its boot, then the area's load) | 2.5–2.8 s |
| Meshes fetched before a run's first room | 3,228 | 22 (1-1: 16 arena, 6 enemy), a weapon, the party's pets |
| Portal to first room, played in place (Studio only) | 0.7 s | 0.7 s |
| Run client: Workspace instances | 9,657 | 992 |
| Run client: ReplicatedStorage instances | 4,890 | about 1,620 |
| Run client: texture memory (`GraphicsTexture`) | 4,169 MB | 203 MB |
| Run client: content requests queued at once, at most | 2,018 | 409 |
| Run client: worst frame while loading | 413 ms | 135 ms |
| Lobby client: ReplicatedStorage instances | 4,539 | 3,548 |
| Lobby client: sounds made at join | 255 (72 files) | 54 (29 files), the rest 20 s on |
| Place file | 14.36 MB, 268,653 instances | 4.81 MB, 2,026 instances |
| Loading the animation saves back (every server did) | 0.31 s | gone |

"Run client, before" is a run played from the lobby in Studio on main,
which is what a live run's client also held (its server built the same
lobby and models); the two run-server rows above it are from Studio's new
`DevRunServer` (below), with the old boot's time added for "before". The
lobby client's own numbers (texture memory about 4.1 GB, 2,018 requests,
its 251 models drawn by 21–23 s) are unchanged: see the options.

**Measured live** (2026-11-30, version 1245, the owner's PC, a new server
each time; times from the Roblox client's own log and the servers' F9 log):

| | Live |
|---|---:|
| Lobby server: start to ready | 1 s |
| CONTINUE pressed to the first room live (1-2) | about 14 s (the owner's 2026-11-25 playtest: about 20 s) |
| of that: Roblox reserving the server and teleporting | about 5 s |
| of that: the run's server, client ready to room live | about 8 s |
| The run's server: its stage's meshes | 79 in 1.32 s (not 3,228) |
| TRY AGAIN, and NEXT LEVEL, to their first room | about 2 s |
| BACK TO LOBBY pressed to the lobby on screen | about 10 s, no kick |

The run's server booted in 1 s, made the player's session 1 to 2 s later,
and then waited 4 to 5 s before the run could start, and only then asked
for the stage's meshes. **Since 2026-11-30** (#715, live in version 1250)
that fetch starts as the leader joins (`StageAssets.prefetch`, from
`Party.onAdded`, as the tutorial's already did) and the party's pets as
their saves come in (`prefetchPets`). The level named at the join is the
client's word, so it only fetches; the stage played is still decided from
the leader's save (`Lobby.levelOpen`), and everything else still waits
behind the first stage (`ensured`).

**Measured live after it** (2026-11-30, version 1250, 1-3, a new server):
client ready to the first room live took 8.40 s, where 1-2 took 8.36 s on
version 1245. **The prefetch alone saved nothing.** The run's server said
why: `[StageAssets] stage 9: asked for 4.5 s ahead, ready 1.19 s after the
run could start (0 more meshes)`. The stage's meshes were in, and the
1.19 s was the party's two pets and their effect pieces, built in that
same second. Pets are read from the save, and the save arrived at the
moment the run could start.

So the wait is the save, not the avatar (the 2026-11-30 note above first
blamed the avatar, wrongly). `Data/PlayerData.load` takes the save's lock
as the player joins; the lobby's server is still writing its leaving save
at that instant, so the first try finds the lock held, and the next try is
a flat 4 s later (`LOAD_WAIT`, as it then was). Both live runs show that gap (session to
run start: 4 s, then 5 s), and Studio, which has no lock, starts 1.4 s
after the join. No log line prints a held lock, so this is read from the
code and the two timelines, not seen directly.

**Built 2026-11-30 (the owner: "Yes, do it"), published as version 1251,
and slower:** the lock was tried again 0.5 s, 1.5 s and 3.5 s after the
first look, then every 4 s (#717), with the same 40 s of patience before
the rejoin message. Timed live on 2026-12-01, two portals of two took
longer than before: client ready to the first room 11.21 s and 11.55 s
(1-3, new servers), where version 1250 took 8.40 s. Both run servers
printed `[Data] <player>'s save was still held by their last server:
loaded on try 5, 7.5 s in`: the three early tries all found the lock
held, and the old flat wait had loaded it at 4 s. The trip back to the
lobby printed no such line: the lobby's first try found the save free.

The reading: Roblox answers a key's reads from a cache each server keeps
for 4 s, so a try made within 4 s of the first is shown the same held
lock again, whatever the lobby has written since. The cache is documented
for `GetAsync` (Roblox's data store docs, read 2026-12-01); that an
`UpdateAsync`'s own read comes from it is what the two timings show
(every try inside 4 s blind, the first one past it not), not what the
documentation says.

**Built 2026-12-01, published as version 1253:** between tries the server reads
the record past that cache (`GetAsync` with `UseCache` off, every 0.5 s
for 6 s, then every 2 s) and tries the moment a read shows the lock free
(`SaveLock.keepTrying`, `looksFree` in `Data/PlayerData`). A try still
comes every 4 s whatever the reads say, as it did before any of this, so
a read that fails or misleads costs nothing against version 1250. The
read only decides when to try: the lock is taken by the same one write
under the same rule, and who may load or write a save is unchanged. A
player held the whole 40 s costs 29 reads and 11 tries, inside a
server's 60 reads a minute (40 more for each player).

**Measured live after it** (2026-12-01, version 1253, 1-3, new servers;
the Roblox client's own log and the servers' F9 log):

| | Client ready to the first room |
|---|---:|
| Version 1250, the flat 4 s wait | 8.40 s |
| Version 1251, the early tries (#717) | 11.21 s, 11.55 s |
| Version 1253, the save free at the first try | 3.54 s |
| Version 1253, the save held at the first try | 4.01 s |

On the second portal the run's server printed `[Data] <player>'s save was
still held by their last server: loaded on try 2, 0.9 s in (read as free
after 0.6 s, ...)` (the end of the line ran off the console). The first
fresh read, half a second in, saw that the lobby had let go, and the try
straight after it took the lock. So the reading above held: the lobby
lets go within about a second of the join, and it was the cache, not the
lobby, that kept version 1250 waiting 4 s. On the first portal the lobby
had already let go when the run's server asked (no such line), and the
stage was `asked for 0.6 s ahead, ready 0.29 s after the run could
start`. The trip back to the lobby found the save free at its first try,
as it had on version 1251.

From the CONTINUE press the first room is now about 11 s away, where it
was about 14 s (the press is timed only to about a second). Roblox
reserving the server and teleporting, about 6 s and not ours to shorten,
is now the larger part.

Checked in Studio only as far as Studio goes: it has no data stores, so
neither the lock nor the cache exists there. The loop runs under a spec
with its own clock (a release seen at 1.2 s is taken at 1.5 s; no read,
or a failing one, leaves the 4 s tries; a misleading one is tried once a
second). **Not measured:** a party of several players arriving together,
and a phone.

**Left alone, and why:**

- The lobby still fetches all its 428 pictures and draws all 53 pets and
  198 weapon previews at join: the owner asked for exactly that on
  2026-11-08 so no screen opens untextured. It is the bulk of a lobby
  client's memory. An option below.
- `Config/ModelClips` (6.1 MB of source, 142 modules) is sent to every
  client and only read when a model plays; sending each on demand would
  need a new remote path for no visible gain today. Packed since
  2026-12-09 ("Packed clips" below): still sent, at a fifth of the size.
- The audio files: re-encoding means re-uploading, and uploads are scarce
  (14 left).
- Meshes and textures: the models are already lean (above), and Roblox
  stores no texture above 1024 pixels whatever was uploaded.
- A run's server still fetches every enemy and arena once its first room
  is live, so NEXT LEVEL into another area never waits.

### Options the owner decides (each would be seen)

1. **The lobby's pictures on demand.** Fetch a screen's pictures as it
   first opens instead of all 428 at join. Saves most of the lobby's
   texture memory (about 4 GB reported on the test PC; a phone is given
   smaller copies by Roblox) and most of its 2,018 requests; a screen's
   first opening may show a picture a moment late, which is what the
   2026-11-08 preload was added to stop.
2. **Smaller UI pictures.** Many are uploaded at 1024 pixels and shown at a
   few hundred. Uploading them again at twice their size on screen costs
   no audio budget and should look the same, but it is several hundred
   pictures to check against their references.
3. **Only the pets and weapons a player owns, in the lobby.** The rest
   when the Dex, an egg or a chest first shows them. Same trade as 1.

## Loaded before it is shown (2026-12-05)

Owner: "make sure everything loads correctly before displaying and there is no missing models or
textures". The check of every screen is in `docs/FIXES.md`; these are the costs, measured in Studio with
every asset already on this computer's disk, so they are the least they can be.

| | Before | After |
|---|---|---|
| Lobby arrival: cover lifts | on arrival; the lobby filled in over about 5 s | 4.7 s after arrival, the lobby whole |
| Lobby: all 464 pictures in | about 6 s after arrival | 5.8 s (asked in order of need) |
| Holding the lobby for every picture (tried, not kept) | - | 9.5 s |
| A level's start (1-2, cached): cover up to cover lifted | no hold | 0.95 s |
| 1-5, a waves level | no hold, its waves' enemies not sent | 1.12 s, four kinds sent |
| Endless | no hold, nothing sent | 1.73 s, 78 enemy meshes sent |
| NEXT LEVEL, Victory to the next room | no hold | 0.90 s |
| A panel with a picture not yet fetched | shown blank, filled in | out of sight 0.33 s, then shown |

Two things worth knowing: `PreloadAsync` fetches in the order it is asked (the first frame's 36 pictures
took 5.6 s behind 251 preview models, 4.6 s asked first), and asking it about 600 labels that are already
in still costs 2 s, so the holds skip the warm sets (`Preload.screens`).

## Loading ahead: the next room and the cards (2026-10-26)

Owner, after a playtest: "next rooms need to preload while playing current
room (very important) … I also want icons to preload as well".

- **The next room is built mid-fight.** `Balance.Run.prepareDelay` (3 s) into
  each room the server builds the next one (`Arena.prepare`) and parks it in
  `ReplicatedStorage.NextArena`, so its ~560 parts reach every client during
  the fight; at the door `Arena.build` only moves it into Workspace. The
  client (`Fx/RoomPreload`) preloads the parked room's meshes and textures and
  the enemies it brings (its `Roster` attribute: meshes, NEW ENEMY! picture
  and sheet, a boss's banner icon and the boss music). Sounds already load at
  join; enemies animate from data, so there are no animation assets.
- **Card images load from the story on** (`UI/Cards/CardPreload`): every
  `CardAssets` image is fetched, the class's first; on tiers with
  `DeviceTiers.warmCardImages` (Medium, High) the class's images are also
  kept drawn off-screen (about 50 MB of video memory), so a hand draws them
  on its first frame. Low only downloads them.

Measured in Studio on the test PC (Mossy Glade run; door = `DebugRoom` to
the next room, which is what walking through it does):

| | Before | After |
|---|---:|---:|
| Server work at the door (room built + enemies spawned) | 10–12 ms | 5–6 ms (49 ms for King Bloblin's room, his model) |
| Building the next room in the background, mid-fight | — | 6–7 ms |
| Next room's content preloaded, after it was parked | — | 0.25–0.73 s (about 6 s before anyone can reach the door) |
| Worst frame on the first door of a fresh Play (room 6 → 7) | 334 ms, once* | 21 ms |
| Worst frame on later doors (content already cached) | 20–37 ms | 21–37 ms |
| A hand of three never-shown icons, until all are drawn | 317–348 ms | 65 ms (all 50 icons fetched before the first hand) |

*Taken once, on main. Later in the session the same door with preparing
switched off (`prepareDelay` = 1e6) also ran 21 ms, so that 334 ms frame
was first-load content or noise, not something every door does on a PC.

What Studio cannot show: the replication saved at the door on a real
network (Studio's server is local, `DataReceiveKbps` reads 0) and a phone's
cold cache. Studio keeps content cached for the whole session, so only
the first door of a session is cold there.

## The whole-game playthrough (2026-12-06)

A bot played all 44 levels of the six areas in Studio with
`ScriptProfilerService` on the client (owner: "anywhere that the game can be
compacted to run better without sacrificing quality"). At 60 fps the client's
scripts took 1.1 to 1.3 ms a frame and the server about 1% of a core; memory
and instance counts stayed flat over three hours (no leak). What it found, all
fixed with nothing seen to change:

- `UI/RoomSign` searched the whole Workspace for the exit gate every frame
  (29 to 72 ms of each 8 s profiled). It keeps the gate's lintel now.
- `Fx/ForestAmbience` set a CFrame per leaf, mote and bird (72 to 84 ms per
  8 s): one `BulkMoveTo` a frame, and leaves over the crowns skip the landing
  test.
- A run's coin sent the whole profile (about 12 KB) on every pickup, about 21
  times a minute, and a dozen client screens rebuilt on each. `Data/Wallet`
  sets the `Coins` attribute at once and sends the profile once, 2 s after the
  first pickup of a burst.
- `UI/Cards/DraftScreen`'s heading, `UI/StationScreen`'s wallet pills and
  nearby test, and `Fx/Shots/Play`'s kept list: small per-frame work that ran
  with nothing on screen to show for it.

Left alone: `Fx/SkyDrift` (100 ms per 8 s in the Windswept Cliffs; stepping it
less often would show).

## Packed clips (2026-12-09)

Owner, checking the live game on launch day: "everything needs to be
compacted more so everything will load faster".

**What was still big at a join.** Every join (the lobby, and every portal,
since a run is its own server) sends the client all of `Shared` and all of
the client's code, compiled. Measured with Luau's own compiler (Lune 0.11,
optimisation 1), each module also compressed with zstd as a stand-in for
what goes down the wire:

| | compiled | compressed |
| --- | --- | --- |
| `Shared` | 10.25 MB | 2.00 MB |
| of which `Config/ModelClips` (153 modules) | 6.63 MB | 1.03 MB |
| the client's code | 1.91 MB | 0.92 MB |

The clips were two thirds of it: 441,920 numbers written out as Luau
tables, each costing an instruction and an eight-byte constant.

**What was done.** Each clip module is now one string
(`Util/ClipPack`): a list of numbers is kept as whole numbers of one, two
or four bytes with the count of decimal places they were written to, and
every name is written once. The module unpacks it into the same tables the
first time its model is used, so nothing that reads a clip changed.

| | before | after |
| --- | --- | --- |
| `Config/ModelClips`, source | 6.42 MB | 3.11 MB |
| `Config/ModelClips`, compiled | 6.63 MB | 1.34 MB |
| `Config/ModelClips`, compressed | 1.03 MB | 0.44 MB |
| all of `Shared`, compiled | 10.25 MB | 4.96 MB |
| code sent at a join, compiled | 12.15 MB | 6.87 MB |
| code sent at a join, compressed | 2.93 MB | 2.33 MB |
| the place file (`rojo build`) | 4.98 MB | 4.79 MB |

**Nothing is rounded.** `0.4773` in a source file is the double nearest
4773 / 10000, and 4773 / 10000 computes that same double, so a packed list
unpacks to the numbers it was given. `tools/pack_clips.luau` loads each
module before and after and replaces the file only if every key, string and
number is the same; a second script compared all 153 against `main`'s:
441,920 numbers, 38,734 tables and 6,413 strings, none different. The
models look and move exactly as before, because the data is the same data.

**What it costs.** Unpacking takes longer than running a table
constructor: on the test PC all 153 modules load in 41 ms packed, where
they took 6 ms; the largest (Glimmerhorn) 4.5 ms where it took 0.8 ms, the
average a quarter of a millisecond. Each is paid once, the first time that
model is shown, and no client shows them all.

**Keeping it packed.** The generators (`glb_clips_to_luau.py`,
`pet_motions.py`) still write tables;
`lune run tools/pack_clips.luau` packs whatever is not packed, and
`tools/check.sh` fails on a module left unpacked ("clips packed").
`tests/ClipPack.spec` pins the packing and that every module unpacks into
a model.

**Not measured:** the join itself, live or in Studio (Studio was in use
for the launch fixes), and a phone. The saving is in bytes sent and
parsed, about 0.6 MB compressed of 2.9 MB at every join; on a slow phone
connection that is the better part of a second, on a fast one little.

**Looked at and left alone:**

- `Config/PetModels` and `Config/ImportedModels` (1.36 MB compiled, 0.35 MB
  compressed together): the client reads both (pets at heel, the hatch
  stand, a room's preload), so they cannot move to the server.
- `Config/Balance` (0.51 MB compiled) and `Config/WeaponAnimations`
  (0.40 MB): both compress to under 50 KB as they are.
- A run's server: it already builds no weapon previews and only the
  party's own pets.
- The lobby's 464 pictures and 251 preview models: still fetched behind
  the lobby at every arrival, as the owner asked on 2026-11-08. They do
  not hold the loading screen (it lifts on the lobby's world and first 36
  pictures), but they are most of a lobby client's downloads and memory.
  The three options above still stand, and each would be seen.

## Not covered yet

- The Thornwood outer forest was being changed by another session during
  this pass; it is measured above but not optimised, and nor is
  `Fx/ForestAmbience` (falling leaves, fireflies, birds: about 0.06–0.13
  above), which moves its parts one by one and is next. The Broodmother's
  model is option 1's biggest boss (119 parts to 38).

## How these were measured

- `python -I tools/glb_stats.py <glb>...`: a GLB's triangles, primitives,
  materials, animated joints and the merge estimate.
- `tools/studio/perf_room.luau` (Client, playing, Studio focused): jumps to a
  room, then the triangles and draws drawn, GPU and render-thread ms, the
  visible parts, and the busiest client scripts.
- What a join sends in code: compile every module of `src/shared` and
  `src/client` with Lune's `luau.compile` and add up the bytecode, and the
  same again through `serde.compress("zstd", …)`. An estimate of the wire:
  Roblox's own compression is not ours to see.
- Phones' budgets: set `DevTier` on the Workspace to "Low" in Edit, then Play.
- A run's own server: set `DevRunServer` on the Workspace to "portal:level"
  ("1:1") and `SkipIntro` to true in Edit, then Play: the server boots as
  that level's run server (no lobby, the stage's meshes first). "1:1:stay"
  refuses the trip back, to see the lobby stand in. Clear both afterwards.
- Loading times: a Script in ServerScriptService and a LocalScript in
  ReplicatedFirst that note `os.clock()` at `InLobby`, `ClientReady` and
  `Arrived`, with `Stats:GetMemoryUsageMbForTag` and
  `ContentProvider.RequestQueueSize`; `LogService.MessageOut` times are late
  by up to a second, so time by attributes. Remove both before Studio is
  given back.
- Studio only renders while its window has focus: a frame count of zero or a
  black capture means focus it. A long execute_luau call on the Play client
  that never yields fails with "Target is not reachable".
