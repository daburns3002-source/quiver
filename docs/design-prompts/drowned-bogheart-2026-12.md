# Drowned Village and Bogheart: Claude Design prompts (2026-12-06)

The owner, 2026-12-06: "build the drowned village and bogheart content".
The Drowned Village's three benched enemies, Bogheart's fourth (the Toxic
Toad, from the cut Sunken Marsh: its spit leaves poison on the ground), and
the three pets the Drowned Village Egg waits on. One Design chat per model,
its reference attached. Check front, side and 3/4 against the reference
before asking for clips; keep fixing until it matches (owner's 1:1 rule).
Enemy clips the game plays by name: `Idle`, `Move`, `Attack wind-up`,
`Death`, plus each one's own below. Pet clips: `Idle`, `Follow`, `Attack`.

## Drowned Zombie -> `drowned_zombie.glb`
Attach: `assets/concepts/blocky/enemies/act2/drowned_zombie.jpg`
```
Roblox enemy in blocky voxel style, built from stepped cubes like Steal an Egg / Minecraft, no round shapes.

Drowned Zombie: a shambling drowned villager of a flooded fishing village, slow and relentless. Standing hunched a little forward, both arms reaching out in front, cartoon-spooky.
A big bone-white cube skull head, wider than the body, cracked across the top, with two dark square sockets holding glowing lime-green square eyes.
A thick mop of hanging seaweed strands in olive and moss green with yellow-green top edges covers the top, sides and back of the head and drapes over the shoulders and body as a ragged coat down to the knees: many separate stepped strands, not a cape.
Slate grey-blue arms and hands with blocky fingers, a brown rope belt, slate grey-blue legs with dark feet.
No clipping: no part pokes through another, every piece sits flush on what it touches, no two faces share a plane. Low poly, under 8k triangles. Match the attached reference image.
Show front, side and 3/4 view on a plain background.
```
Clips once it matches: `Idle`, `Move` (a slow shamble), `Attack wind-up`
(arms raised), `Death` (collapses into a heap on the ground and stays
there), `Rise` (gets back up from that heap to standing).

## Ditch Eel -> `ditch_eel.glb`
Attach: `assets/concepts/blocky/enemies/act2/ditch_eel.jpg`
```
Roblox enemy in blocky voxel style, built from stepped cubes like Steal an Egg / Minecraft, no round shapes.

Ditch Eel: a big swamp eel of a flooded fishing village, rising out of the muddy ground to bite. Rising in an S-curve with the head high and looking forward, the lower body going down into the ground.
A thick heavy body, about twice as wide as you'd think, overlapping stepped plates, not stacked slices; dark moss green with lighter green top edges and a cream-yellow belly.
A row of stepped yellow-green fin spikes runs from the top of the head down the whole back.
A big wedge head with brow ridges, glowing yellow-green square eyes, a wide open mouth with a red inside and white square fangs.
A flat ring of brown mud with a few grey stones round the body where it leaves the ground, as its own part named Mud.
No clipping: no part pokes through another, every piece sits flush on what it touches, no two faces share a plane. Low poly, under 8k triangles. Match the attached reference image.
Show front, side and 3/4 view on a plain background.
```
Clips once it matches: `Idle` (sways), `Move` (slides forward low over
the mud), `Emerge` (rises up out of the mud from hidden), `Attack wind-up`
(rears back, mouth open), `Charge` (lunges forward and snaps), `Death`.
The game hides it while it is under the floor (`EnemyBurrow`), so no dive
clip is needed.

## Bell Ringer -> `bell_ringer.glb`
Attach: `assets/concepts/blocky/enemies/act2/bell_ringer.jpg`
```
Roblox enemy in blocky voxel style, built from stepped cubes like Steal an Egg / Minecraft, no round shapes.

Bell Ringer: a small hooded skeleton who rings the drowned village's bell, eerie but cute. Standing upright, a big bronze hand bell held out in its right hand.
A big pointed hood and a long ragged robe in grey-green with lighter top edges, a tan cross-stitched patch on the hood, a dark maroon scarf wrapped round the neck with one end hanging down the back.
Inside the hood a bone-white skull face with glowing green square eyes, in shadow.
Pale grey-green hands coming out of wide sleeves, every hand connected through a wrist into its sleeve; a brown rope belt with a small bronze bell; dark brown boots.
The hand bell: bronze-gold, as tall as the head, a dark handle, a small triangle mark on its face.
No clipping: no part pokes through another, every piece sits flush on what it touches, no two faces share a plane. Low poly, under 8k triangles. Match the attached reference image.
Show front, side and 3/4 view on a plain background.
```
Clips once it matches: `Idle`, `Move`, `Attack wind-up` (lifts the bell
high and rings it, swinging it down hard twice; it plays until the echo
lands, so it loops cleanly), `Death`.

## Toxic Toad (Bogheart) -> `toxic_toad.glb`
Attach: `assets/concepts/blocky/enemies/act2/toxic_toad.jpg`
```
Roblox enemy in blocky voxel style, built from stepped cubes like Steal an Egg / Minecraft, no round shapes.

Toxic Toad: a big squat poison toad of glowing fungus caverns, a spitter. Sitting crouched on all four legs, wide and heavy, facing forward.
A broad body wider than it is tall, a pale cream stepped belly, thick bent front legs and big folded back legs at the sides.
Deep purple skin with lighter violet top edges and many raised darker purple warts stepping over the back and head.
Two huge bulging eyes on top of the head, glowing lime green with dark square pupils; a wide flat mouth across the front.
Thick glowing lime-green slime drips over the back, down the sides and from the corners of the mouth, in stepped drips.
No clipping: no part pokes through another, every piece sits flush on what it touches, no two faces share a plane. Low poly, under 8k triangles. Match the attached reference image.
Show front, side and 3/4 view on a plain background.
```
Clips once it matches: `Idle` (throat pulses), `Move` (a hop), `Attack
wind-up` (puffs up its throat, then thrusts its head forward and spits,
mouth wide; it plays until the glob lands), `Death`.

## Dock Otter (Common pet) -> `dock_otter.glb`
Attach: `assets/concepts/blocky/pets/drowned/01_dock_otter_views.png`
```
Roblox pet in blocky voxel style, built from stepped cubes like Steal an Egg / Minecraft, no round shapes.

Dock Otter: a chubby brown river otter, a cute common pet of a flooded fishing village. Standing on all four short legs, head up, smiling.
A big head on a smaller chubby body, a long flat paddle tail behind.
Warm brown fur with darker brown back, a cream face patch, muzzle and belly, small round ears.
Big orange eyes with dark pupils and a white glint, a dark nose, a happy open mouth.
A slate-blue flat sailor cap with a small green leaf and a little grey cork on top; slate-blue feet and a slate-blue tail.
No clipping: no part pokes through another, every piece sits flush on what it touches, no two faces share a plane. Low poly, under 5k triangles. Match the attached reference image.
Show front, side and 3/4 view on a plain background.
```
Clips once it matches: `Idle`, `Follow` (a waddle), `Attack` (a tail slap
on the ground).

## Reed Duck (Common pet) -> `reed_duck.glb`
Attach: `assets/concepts/blocky/pets/drowned/02_reed_duck_views.png`
```
Roblox pet in blocky voxel style, built from stepped cubes like Steal an Egg / Minecraft, no round shapes.

Reed Duck: a round little duckling, a cute common pet of a flooded fishing village. Standing upright on two short legs, looking forward.
A big cube head on a smaller chubby body; cream white with pale shading under the belly.
A wide flat orange beak, two big dark eyes with a white glint, orange feet.
Slate-blue wings folded at its sides and a slate-blue tail tuft.
A sprout of three bright green reed leaves standing up on top of its head.
No clipping: no part pokes through another, every piece sits flush on what it touches, no two faces share a plane. Low poly, under 5k triangles. Match the attached reference image.
Show front, side and 3/4 view on a plain background.
```
Clips once it matches: `Idle`, `Follow` (a waddle), `Attack` (a quick peck
forward).

## Toll Prince (Legendary pet, the Old Tollcrab's heir) -> `toll_prince.glb`
Attach: `assets/concepts/blocky/pets/drowned/11_toll_prince_views.png`
```
Roblox pet in blocky voxel style, built from stepped cubes like Steal an Egg / Minecraft, no round shapes.

Toll Prince: the young heir of the Old Tollcrab, a legendary pet of a flooded fishing village. A small red hermit crab standing on its legs under a big bell it wears as its shell, proud and cheerful.
The bell shell: tall, teal with darker teal bands and gold rims, wider than the crab, with green vines and small cream flowers climbing it and a small gold crown on its top.
The crab: coral red with lighter top edges, two chunky claws held up in front, short bent legs, a happy face with square teal glasses over its eyes.
No clipping: no part pokes through another, every piece sits flush on what it touches, no two faces share a plane. Low poly, under 6k triangles. Match the attached reference image.
Show front, side and 3/4 view on a plain background.
```
Clips once it matches: `Idle`, `Follow` (a sideways scuttle), `Attack` (it
rocks its bell shell so the bell tolls).
