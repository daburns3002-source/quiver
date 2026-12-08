# Mini bosses of areas 1 to 4: Claude Design prompts (2026-12-07)

The owner, 2026-12-07, asked whether the mid-area mini bosses (PR #783,
`Config/MiniBosses`) should stay giants of existing enemies or get models of
their own: "Own models". These four replace the giants of areas 1 to 4. Areas 5
and 6 keep their own elites (the Storm Roc, the Glacier Golem).

One Design chat per model. There is no Codex reference sheet for these: the
prompt is the brief, and the three views Design shows are what the owner
approves. Check front, side and 3/4 for clipping before asking for clips.
Names are proposals until the owner says so.

## The roster

| Level | Mini boss | Idea | Why it is its own shape |
|---|---|---|---|
| 1-3 Mossy Glade | **Mossmaul** | a huge old badger with a slab of moss and mushrooms on its back | the glade's only heavy four-legged beast; its enemies and boss are all slimes |
| 2-3 Thornwood | **Thornhusk** | a towering giant woven from bramble vines, a glowing seed caged in its chest | the only tall upright body among boars, a thistle and a vine bulb |
| 3-4 Drowned Village | **Rowback** | a huge alligator carrying an upturned wrecked rowing boat as a shell | long and low; nods at Old Tollcrab living in the village's bell without being a crab |
| 4-5 Bogheart Caverns | **Gloomwing** | a giant cave moth with glowing eye-spots on its wings | the caverns' only flyer |

None repeats a pet, an enemy or a boss of any area (checked against
`docs/PETS-*.md`, `docs/ENEMIES-AND-ARENAS.md`, `docs/BOSSES.md`): no stump,
bear, anglerfish, salamander, beetle, bat, toad, snail or spider. Eyes follow
the acts: amber in the Wilds, pale green in the Lowlands.

Enemy clips the game plays by name: `Idle`, `Move`, `Attack wind-up`, `Death`,
plus each one's own below.

## Mossmaul (Mossy Glade, 1-3) -> `mossmaul.glb`
```
Roblox enemy in blocky voxel style, built from stepped cubes like Steal an Egg / Minecraft, no round shapes.

Mossmaul: a huge old forest badger, the mini boss of a mossy glade, grumpy and heavy. Standing on all four legs, head low and forward, front paws planted wide, ready to charge.
Massive and heavy, shoulders wider than the hips, a deep broad chest, short thick legs with visible shoulders and thighs, not a box body. Big front paws with long cream digging claws.
Dark charcoal-brown fur with lighter brown top edges and a cream belly. A thick slab of bright green moss covers the whole back, with three orange mushrooms and one small sprout growing on it.
A wedge badger head with a tapered muzzle, a wide cream stripe from the nose up over the forehead, small square ears, a black nose, glowing amber square eyes under a heavy brow, two short white fangs.
No clipping: no part pokes through another, every piece sits flush on what it touches, no two faces share a plane. Low poly, under 10k triangles.
Show front, side and 3/4 view on a plain background.
```
Clips once it is approved: `Idle`, `Move` (a heavy trot), `Attack wind-up`
(lowers its head and scrapes a front paw), `Slam` (rears up on its hind legs
and brings both front paws down hard), `Death`.

## Thornhusk (Thornwood, 2-3) -> `thornhusk.glb`
```
Roblox enemy in blocky voxel style, built from stepped cubes like Steal an Egg / Minecraft, no round shapes.

Thornhusk: a towering giant woven from bramble vines, the mini boss of a thorn forest, menacing. Standing upright and leaning forward, very long thick arms hanging down, fists resting on the ground like a gorilla.
Huge shoulders wider than the hips, a stepped barrel chest of thick twisted vines, short thick legs. Dark forest-green vines with bark-brown shading and lighter green top edges.
The front of the chest is an open cage of vines, and inside it sits one glowing amber seed.
Big club fists studded with large plum-purple thorns, and a ridge of big plum thorns across the shoulders and down the back.
A small blocky head sunk between the shoulders: a cream bark mask with two hollow glowing amber square eyes and a jagged mouth, a crown of short thorns on top.
No clipping: no part pokes through another, every piece sits flush on what it touches, no two faces share a plane. Low poly, under 10k triangles.
Show front, side and 3/4 view on a plain background.
```
Clips once it is approved: `Idle`, `Move` (a knuckle-walk), `Attack wind-up`
(lifts both fists over its head), `Slam` (brings both fists down on the
ground), `Death` (the vines fall apart into a heap, the seed going dark).

## Rowback (Drowned Village, 3-4) -> `rowback.glb`
```
Roblox enemy in blocky voxel style, built from stepped cubes like Steal an Egg / Minecraft, no round shapes.

Rowback: a huge old swamp alligator carrying a wrecked rowing boat on its back, the mini boss of a flooded fishing village, slow and menacing. Standing low on all four legs, head raised a little, jaws slightly open.
A long heavy body low to the ground, thick bent legs out at the sides with clear joints, a thick tail tapering to the tip with a row of stepped ridges. Slate grey-blue armoured hide with teal top edges and a bone-white belly, overlapping plates, not stacked slices.
An upturned plank-brown wooden rowing boat lies over its back like a shell and wraps down onto the body, cracked, with pale barnacle clusters and olive seaweed strands hanging off it, and one small bronze lantern glowing pale green at the boat's front, above the shoulders.
A long broad wedge head with brow ridges, glowing pale-green square eyes, white square teeth along both jaws.
No clipping: no part pokes through another, every piece sits flush on what it touches, no two faces share a plane. Low poly, under 10k triangles.
Show front, side and 3/4 view on a plain background.
```
Clips once it is approved: `Idle`, `Move` (a slow low crawl, the tail
swaying), `Attack wind-up` (opens its jaws wide and pulls its head back),
`Charge` (lunges forward and snaps shut), `Death`.

## Gloomwing (Bogheart Caverns, 4-5) -> `gloomwing.glb`
```
Roblox enemy in blocky voxel style, built from stepped cubes like Steal an Egg / Minecraft, no round shapes.

Gloomwing: a giant cave moth drawn to glowing fungus, the mini boss of glowing fungus caverns, eerie. Hovering upright in the air, wings spread wide, the widest part of the silhouette.
A fat chunky body in three stepped parts, head, chest and a long abdomen, in deep plum purple with darker shading and lilac top edges, a fluffy cream collar round the neck, six short thick legs tucked under the body.
Four thick stepped slab wings, not thin sheets: two big upper wings and two smaller lower wings, dusky purple-brown with moss-green edges. Each upper wing carries one large glowing cyan eye-spot with a dark ring round it.
A blocky head with two big glowing pale-green square eyes and two thick antennae swept back, built as stepped combs.
A few glowing cyan spore specks under the wings.
No clipping: no part pokes through another, every piece sits flush on what it touches, no two faces share a plane. Low poly, under 10k triangles.
Show front, side and 3/4 view on a plain background.
```
Clips once it is approved: `Idle` (hovers, wings beating slowly), `Move`
(flies forward), `Attack wind-up` (pulls its wings back), `Flap` (beats its
wings hard forward once), `Death` (flutters down and lies still).

## Built (2026-12-08)

Owner: "Signed in", then "redo these i changed the effort to fable high",
"Fix those two", "Lock, add clips", and "Yes, download".

| Model | Design project | State |
|---|---|---|
| Mossmaul | `14e6552f-a957-4021-b676-37df543f1fd2` | in the game (1-3) |
| Thornhusk | `1f2465c8-aaf8-4215-83eb-830f903bf696` | in the game (2-3); its clips build stalled three times and was restarted |
| Rowback | `83b2f427-95f1-4593-9150-6186010933ee` | in the game (3-4) |
| Gloomwing | `02ca00e0-78c9-48ca-a731-d9b45deb084c` | in the game (4-5), leaned back |

(`https://claude.ai/design/p/<id>`.) All four were built with Fable 5.2 at
High, one chat each, and each took one fix round before its clips.

**Out of Design without a download.** The desktop app's browser pane drops
downloads, so each GLB was exported from a local copy of its page: the
project's files read through Design's own `GetFile` call, sent to a small
local server by a form post, served back from `127.0.0.1`, and the stage's
`_exportGlb()` called there (docs/PIPELINES.md, "A Design GLB without a
download"). The GLBs are in `assets/models/enemies/minibosses/`.

**Into the game** by docs/PIPELINES.md's enemy route with no Studio import:
`tools/merge_joints.py` (Mossmaul 24 parts, Thornhusk 33, Rowback 57, Gloomwing 27), an
Open Cloud Model upload each (`assets/models/miniboss_model_assets.json`),
read back (`assets/models/miniboss_dumps/`), then the two generators.
Gloomwing's GLB was leaned back first (`tools/glb_tilt.py gloomwing.glb
gloomwing.glb 55`).

**Card pictures** (`assets/ui/new_enemy/art/{mossmaul,thornhusk,rowback,gloomwing}.png`)
are the models themselves, rendered from the same local page on a clear
ground and cut to 512 px. They are 3D renders, not Codex's 2D drawings like
the other enemies' cards.
