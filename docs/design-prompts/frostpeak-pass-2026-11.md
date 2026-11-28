# Frostpeak Pass (area 6): Claude Design prompts (2026-11-28)

One Design chat per model, its reference attached. Check front, side and
3/4 against the reference before asking for clips; keep fixing until it
matches (owner's 1:1 rule). Enemy clips the game plays by name: `Idle`,
`Move`, `Attack wind-up`, `Death` (and `Throw` for the Yeti, `Stomp` for the
golems).

## Snow Sprite -> `snow_sprite.glb`
Attach: `assets/concepts/blocky/enemies/act3/snow_sprite.jpg`
```
Roblox enemy in blocky voxel style, built from stepped cubes like Steal an Egg / Minecraft, no round shapes.

Snow Sprite: a small floating snowflake spirit of a frozen mountain pass, cute but cold. Floating upright, facing forward.
A chunky snow-white cube head that is also its whole body, with pale ice-blue shading on its lower edges, not a flat tile.
Six thick stepped snowflake arms growing out of the cube's edges, up, down and four diagonals, each ending in a three-lobed tip with one bright blue diamond crystal set in it.
Big square dark-blue eyes with glowing pale-blue centres, a tiny frown, three small blue diamonds on the forehead.
Under the bottom arm a short tail of five small loose ice cubes trailing down.
No clipping: no part pokes through another, every piece sits flush on what it touches, no two faces share a plane. Low poly, under 10k triangles. Match the attached reference image.
Show front, side and 3/4 view on a plain background.
```

## Yeti -> `yeti.glb`
Attach: `assets/concepts/blocky/enemies/act3/yeti.jpg`
```
Roblox enemy in blocky voxel style, built from stepped cubes like Steal an Egg / Minecraft, no round shapes.

Yeti: a squat shaggy snow ape of a frozen mountain pass, a heavy thrower. Standing upright on two short legs, holding a big snowball against its chest in both hands.
Massive and heavy: a huge rounded mound of a body made of overlapping stepped tufts of cream-white fur, lighter on the top edges, the tufts hanging over the shoulders and brow like a shaggy coat, not a box body.
A dark slate-grey face sunk under the fur brow with two glowing pale-blue square eyes and a small blocky nose.
Thick arms ending in dark slate-grey hands with separate fingers; short legs with dark slate-grey feet.
The snowball: a pale ice-blue faceted cube ball as wide as its chest.
No clipping: no part pokes through another, every piece sits flush on what it touches, no two faces share a plane. Low poly, under 10k triangles. Match the attached reference image.
Show front, side and 3/4 view on a plain background.
```

## Frost Golem -> `frost_golem.glb`
Attach: `assets/concepts/blocky/enemies/act3/frost_golem.jpg`
```
Roblox enemy in blocky voxel style, built from stepped cubes like Steal an Egg / Minecraft, no round shapes.

Frost Golem: a heavy stone golem of a frozen mountain pass, grown over with ice. Standing hunched and wide, arms hanging, fists near the ground.
Massive and heavy like a living boulder: huge shoulders wider than the hips, a broad chest block, very long thick arms with oversized fists like a gorilla, short thick pillar legs with blocky feet.
Pale periwinkle blue-grey stone blocks with lighter top faces, darker slate-blue blocks at the joints, waist and neck.
A square stone head set low between the shoulders with two dark square sockets holding white-glowing square eyes.
Bright sky-blue ice crystals, tall pointed prisms, growing in clusters from both shoulders, down the back, on the forearms and fists and on the knees.
No clipping: no part pokes through another, every piece sits flush on what it touches, no two faces share a plane. Low poly, under 10k triangles. Match the attached reference image.
Show front, side and 3/4 view on a plain background.
```

## Glacier Golem (elite) -> `glacier_golem.glb`
Attach: `assets/concepts/blocky/frostpeak/glacier_golem_views.png` (Codex, from the Frost Golem's sheet)
```
Roblox enemy in blocky voxel style, built from stepped cubes like Steal an Egg / Minecraft, no round shapes.

Glacier Golem: the towering elite ice golem of a frozen mountain pass, the biggest of its kind. Standing tall and wide, arms hanging, fists clenched, menacing.
Massive and heavy like a living mountain: huge shoulders wider than the hips, a broad chest block, very long thick arms with oversized fists, thick pillar legs.
Pale periwinkle blue-grey stone blocks with lighter top faces, darker slate-blue blocks at the joints and waist. Thick caps of white snow on both shoulders and on the feet.
A square stone head with two dark sockets holding white-glowing square eyes, and a crown of three tall sky-blue ice crystals on top.
Big bright sky-blue ice crystals in a ridge down the whole back, over both shoulders, and plated over the forearms, fists and knees.
No clipping: no part pokes through another, every piece sits flush on what it touches, no two faces share a plane. Low poly, under 10k triangles. Match the attached reference image.
Show front, side and 3/4 view on a plain background.
```

## Rimeheart, the Yeti King -> `rimeheart.glb` (Fable 5.2)
Attach: `assets/concepts/blocky/frostpeak/boss08_rimeheart_views.png` (Codex, from `boss08_rimeheart.jpg`)
```
Roblox boss in blocky voxel style, built from stepped cubes like Steal an Egg / Minecraft, no round shapes.

Rimeheart, the Yeti King: a massive crowned yeti, the boss of a frozen mountain pass, proud and menacing. Standing upright, chest out, arms hanging at his sides, fists closed.
Massive and heavy like a living mountain: huge shoulders wider than the hips, a deep stepped chest, very long thick arms with oversized fists, thick pillar legs.
Snow-white stepped fur blocks with pale lilac-grey shading underneath; slate blue-grey face, fists and toes; two small ivory tusks; glowing pale-blue eyes under a heavy white brow.
A gold crown set with tall pale-blue ice crystals. Gold pauldrons, bracers and belt, each with ice crystals; a dark-blue loincloth hung with crystals.
A big glowing blue ice heart in the middle of his chest inside a ring of small crystals.
No clipping: no part pokes through another, every piece sits flush on what it touches, no two faces share a plane. Low poly, under 12k triangles. Match the attached reference image.
Show front, side and 3/4 view on a plain background.
```
Clips to ask for once it matches: `Idle`, `Walk`, `Roll_Windup` (packs a
snowball in both hands at his chest), `Roll_Throw` (bowls it forward along
the ground), `Pound_Windup` (both fists raised overhead), `Pound` (fists
slammed into the ground and held there), `Fist` (a backhand sweep in front),
`Roar` (head back, arms out), `Arms_Up` (both arms held up, chest open,
loops), `Death`.

## Arena kit -> one GLB per piece, `assets/models/arenas/frostpeak_kit/`
Attach: `assets/concepts/blocky/arenas/area06_frostpeak_pass.jpg`
```
Model a 3D object: Roblox arena kit in blocky voxel style, built from stepped cubes like Steal an Egg / Minecraft, no round shapes.

Frostpeak Pass arena kit: build the pieces of the attached sheet as separate 3D models, matching its shapes and colours one to one: bright ice blue with paler square patches, snow white with faint lilac shading, slate grey stone, dark brown wood, royal-blue roof tiles, warm glowing lanterns. One page with a button per piece; the selected piece is shown alone, so Download GLB exports just that piece.

Every piece: its own root group named as below; 1 unit = 1 metre; front toward +Z; resting on y = 0. Under 1,500 triangles a piece. No clipping: no part pokes through another, every cube sits flush on what it touches, no two faces share a plane.

1 IceWall: a wall section 1.3 wide, 1.5 tall, 0.7 deep: tall ice-blue blocks of uneven heights, each capped with a thick white snow block; its +Z face, toward the room, flat.
2 CornerPillar: a tall stack of ice-blue blocks 0.8 x 2.0 x 0.8 with a snow cap.
3 SnowRock: a chunky slate-grey cube rock 1.4 wide and 1.1 tall with a thick white snow cap and a few small rocks at its foot.
4 SnowDrift: a low mound of white snow blocks 1.6 wide, 0.5 tall, 1.0 deep, stepped down at both ends.
5 IceTile: a flat ice floor tile 1.35 x 0.12 x 1.35, bright ice blue with a few paler square patches and thin darker seams.
6 SnowTile: a flat snow floor tile 1.35 x 0.12 x 1.35, white with faint lilac squares.
7 IceCrystalMark: a small glowing pale-blue ice crystal 0.5 tall standing on a flat stepped ring of pale tiles 1.2 wide, lying at y = 0.01.
8 Icicle: a hanging ice-blue icicle 0.4 wide and 1.2 long, stepped to a point, with a snow cap on top.
9 SnowClump: a small pile of three white snow cubes 0.5 wide and 0.3 tall.
10 PassGate: a dark wooden gate 2.6 wide and 2.2 tall on grey stone feet, with a 1.2-wide opening, a royal-blue tiled roof with snow on it and a glowing lantern on each post; two slatted wooden doors filling the opening, each its own part (Door_L, Door_R) so they can swing.

Show the selected piece in front, side and 3/4 view on a plain background.
```
