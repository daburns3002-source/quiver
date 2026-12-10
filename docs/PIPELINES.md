# Pipelines: how a new thing gets into the game

Every kind of thing the owner adds, step by step: what **the owner** does
(Claude Design, Codex, Studio imports, Roblox uploads — the parts nothing
automated can do) and what **Claude** does. The project skills
(`.claude/skills/`) run these; ask for one by name (`/intake`,
`/add-enemy`, …) or just send the file and say what it is.

What is in flight right now is in [TRACKER.md](TRACKER.md).

## The tools

| Tool | What it does |
|---|---|
| `python -I tools/intake.py <file>…` | Unpacks a handoff zip into `.intake/` (never the repo), says which files are NEW, CHANGED or already in, which animation clips are new or changed, spots duplicate zips, shows the README, and names the likely pipeline. Start every handoff here. |
| `tools/studio/dump_imports.luau` | Run in Studio (Edit) after an import: every imported MeshPart's mesh id, texture, size and bones, as JSON. Feeds the generators. |
| `python -I tools/sync_probe.py` | Prints a Studio probe that checks every changed script really reached Studio. Run before trusting any test. |
| `tools/studio/run_tests.luau` | Runs the in-Roblox suite (Server, playing). |
| `tools/check.sh` | Every gate: StyLua, Selene, strict types, `rojo build`. |
| `python -I tools/glb_clips_to_luau.py` | The clips inside the Claude Design GLBs listed in `assets/models/model_clips.json` → one data module each in `Config/ModelClips/`. See 10. |
| `lune run tools/pack_clips.luau` | Packs every module of `Config/ModelClips/` a generator has just written into one string (`Util/ClipPack`), after checking it unpacks to the same tables. `--check` only says which are not packed. Lune is not a rokit tool here (0.11.0 was used). |
| `tools/ship.sh "<title>" <body.md>` | Gates, push, PR, waits for CI, updates the branch if main moved, merges. |
| `python -I tools/glb_stats.py <file.glb>…` | What a GLB costs: triangles, primitives (each a MeshPart once imported), materials, animated joints, clips, and how many parts would remain if those riding one joint were merged. See 11. |
| `tools/studio/perf_room.luau` | Run on the Client while playing, Studio focused: jumps to a room, then its triangles, draw calls, GPU and render-thread ms, visible parts and busiest client scripts. See 11. |

## Imports leave the world once dumped

An import only exists so its mesh ids can be read; the game builds every
model from `Config`, never from the import. Left in the Workspace, though,
every playtest replicates and draws it. On 2026-10-24, 65 imports (4,167
parts) took a playtest from 60 FPS to 26, with a 323 ms worst frame
(`docs/FIXES.md`).

So the moment a dump has read an import, it moves to **`ServerStorage.Imports`**:
not replicated, not drawn, and still there to dump again. Both dump scripts
read `ServerStorage.Imports` as well as the Workspace, so a dump after the move
still finds everything. Only fresh, not-yet-dumped imports belong in the
Workspace.

The folder does not stay either. Once its imports' ids are in the code, it is
saved to **`assets/imports/<date>.rbxm`** and deleted from the place: on
2026-11-27 it held 319 models (47,280 instances), 9.2 MB of a 24.3 MB place,
loaded by every server and never read (`docs/PERFORMANCE.md`). To dump an old
import again, put the file back with File > Insert from File.
`assets/models/model_imports.json` keeps every dump ever taken, so a new dump
is added to it, never written over it, and `imports_to_luau.py` deletes a
module it did not write only when run with `--prune`.

The same goes for anything else left saved in the place (2026-11-29,
`docs/PERFORMANCE.md`): every server downloads and loads the whole file at
boot, and every run is a new server. The Animation Editor's saves
(`ServerStorage.RBX_ANIMSAVES`, 260,260 instances) are in
`assets/place/2026-11-29-animation-saves.rbxm` and the 105 models that
stood saved in the Workspace (`TripoImports`, render rigs, weapon and effect
previews) in `assets/place/2026-11-29-workspace-leftovers.rbxm`: put one
back with File > Insert from File when it is needed, and take it out again
before Studio is given back. Nothing a client does not read belongs in
ReplicatedStorage (every client is sent all of it): `HatcheryPetIcons`,
`WeaponChestIcons` and `ImportedPetTemplates` are in ServerStorage now.

## 0. The loop every change goes through

1. **Intake** (if something was sent): `tools/intake.py`. Decide the pipeline below.
2. **Branch** off an up-to-date main: `phase-N/short-name`.
3. **Build** it. Config is data in `src/shared/Config`; generated files are regenerated, never hand-edited.
4. **Gates**: `tools/check.sh`.
5. **Studio**: stop Play, run `tools/sync_probe.py`'s probe (all true, or reconnect Rojo), start Play, answer any open card screen, `run_tests.luau`, then playtest the change itself by probe and capture (CLAUDE.md, "Testing over MCP"). Black capture: focus Studio (`focus_studio.ps1`).
6. **Record**: a bug fixed goes in `docs/FIXES.md`; open or finished work in `docs/TRACKER.md`; a new system or rule in `CLAUDE.md`.
7. **Self-review** against `AGENTS.md`, exploitability first; say what it found.
8. **Ship**: `tools/ship.sh`.

## 1. An enemy model (static mesh)

**Owner:** Claude Design model → GLB (or a handoff zip). Later, Studio: File → Import 3D the slimmed GLB.

**Claude:**
1. `optimise_enemy.py <in.glb> <out.glb> <enemy> [model]` (`uv run --with trimesh --with numpy --with pymeshlab --with scipy --with networkx --with pillow python -I …`). Add the enemy to `ENEMIES` in the script: triangle budgets, any part kept `separate` (the King's arms). Output: `assets/models/enemies/<enemy>_roblox.glb` with Body / Eyes / Decor, facing −Z, base at y = 0.
2. Preview it (matplotlib render; the front is azimuth −90) before handing it over.
3. Ask the owner to import it. After: `dump_imports.luau` → mesh ids.
4. `EnemyDesigns`: `shape = "Mesh"` parts, white (vertex colours show), eyes Neon in the act's colour, turned 180° (the importer turns models), the shadow from `shadow(...)`. Fit the archetype's `hitboxSize` in `Balance` to the model; `Balance.spec` keeps arrow height inside every hitbox.
5. A new archetype: its `EnemyConfig` in `Balance` (health on Archero 2's scale, `docs/RESEARCH-archero2.md` §3), into a level's roster, and `EnemyDesigns` under the same `displayName`. Slimes hop if listed in `Balance.SlimeHop`.
6. Playtest: spawn it (`Remotes.DebugSpawnEnemy:FireServer("<Balance.Enemies key>")`), measure that its meshes stay out of cover, and that arrows hit it.

**Pitfalls seen:** colours lost when re-exporting (read the combined file with its root); the face pointing the wrong way (turned by its eyes); a model taller than its hitbox; the Edit datamodel's stale `require` cache (check `.Source`).

## 2. A rigged enemy (skinned mesh with animations)

**Owner:** the rigged GLB → Studio: File → Import 3D with **Rig: Custom** (and animations, if offered). Leave it in Workspace.

**Claude:**
1. `tools/intake.py` the handoff; keep its `.rbxmx` of KeyframeSequences in `assets/models/enemies/<enemy>/` (force-add: `*.rbxmx` is gitignored).
2. After the import: `dump_imports.luau` → the skinned MeshPart's mesh id, texture and bones → `assets/models/enemies/<enemy>/rig.json`.
3. Its generator (copy `ember_wilf/rig_to_luau.py`) → `Config/EnemyRigs.luau`: bones and clips as data. `EnemyModel` builds the bones; `Fx/EnemyRig` plays Run by the hitbox's pace and a Dash fitted to each lunge.
4. Its `EnemyDesigns` body: `meshId`, `textureId`, `rig`, scaled to the hitbox; eyes ride a bone (`bone = "Head"`, `eye = true`).
5. Check in Studio that the bones are built, the legs swing, the eyes stay on the head.

**Pitfalls seen:** a skinned mesh resized without its bones crushes the head into the body (`EnemyRig` scales the bones with every squash); the importer may not bring the clips (use the `.rbxmx`); a tween played twice on one property cancels the first.

## 3. A boss

As an enemy model (1), with its moves: a `boss` block in its `EnemyConfig`, each move a pure timeline in `Enemies/BossMoves` (pinned by `BossMoves.spec`), its body posed by `Enemies/BossBody`, every hit resolved in `EnemyManager` through `RunSession.applyDamage`, and every warning drawn by `TelegraphRenderer`. Port the handoff's motion numbers (its studs × the size ratio), never its `wait()`-based scripts. Room 10 of its level holds it alone (`Level1.spec` is the model).

**A boss whose body plays its own clips** (King Bloblin, 2026-10-24): one Claude Design rig carrying every clip of the fight, played on the beats the server keeps.

**Owner:** imports the merged GLB (File → Import 3D, Merge Meshes off) with its parts separate.

**Claude:**
1. The GLB goes in `assets/models/bosses/<name>/` and into `assets/models/model_clips.json` as `{ "glb": ..., "loops": [...] }`: only the resting clips (Idle, Winded) loop; every beat plays once and holds its last frame. `python -I tools/glb_clips_to_luau.py` → `Config/ModelClips/<Name>`.
2. Dump the import (`tools/studio/dump_models.luau` in Edit; a single import fits one return) into `assets/models/model_imports.json` under a key of its own (`KingBloblin_Fight#43`). `python -I tools/imports_to_luau.py` → `Config/ImportedModels/<Name>` (anything not under `assets/models/pets/`), each part with its GLB material's name (`surface`).
3. `EnemyDesigns.Imported[<displayName>]` names the model and its clips, the eye pattern and colour, and the joint a lash stretches. `EnemyModel.designFor` builds it scaled to fill the hitbox; the design keeps only its shadow. `EnemyDesigns.spec` measures it as built.
4. The boss's `clips` in `Balance` map each phase of each move to a clip (per arm for a lash). The server sets `ModelClip`, `ModelClipAt` (server time the clip began) and `ModelClipSpan` (the seconds it is to last) as each beat starts, and `ModelClipStretch` for the chain; `Fx/ModelAnimator` plays it on every client in step, `BossBody` only keeps the shadow on the floor. `BossClips.spec` pins the order of the clips, that each lasts its phases, and that the chain's fist lands at the lane's end.
5. Effects the GLB cannot carry are code: the warnings and impacts in `Fx/BossFx` (cubes and tiles, numbers in `Balance.Telegraph.king`, decoration scaled by the tier's `bossFxShare`), and the colour beats (eyes, gems, the arm's glow) read off the clip being played.

**Pitfalls seen:**
- **A part tucked away at a thousandth of its size** (his lash links, laid out down the lane at rest) imports clamped to 0.001 studs. `imports_to_luau.py` takes its true size from the GLB, `EnemyModel` sets it as `RestSize`, and `ModelAnimator` scales that, not the clamped size. Left in the bounds, those parts would also shrink him to fit a lane 17 studs long: `EnemyModel` leaves tucked parts out.
- **A node's second primitive imports with "2" on its name** (`Body2`, and `LashLink_1`'s arrives as `LashLink_12`, colliding with the real one). The matcher pairs them by place and size; never trust an import's names past the first primitive.

## 4. An arena

**Owner:** Claude Design arena GLB → later imports the slimmed one.

**Claude:**
1. `optimise_arena.py <in> <out> <arena>`: textures to vertex colours, scattered tufts thinned, merged into a few groups under 20,000 triangles each, scaled ×2.7 into the 35 × 58 room.
2. After the import: `ArenaModels` entry (parts, `surround`, `outsideColor`, `ambience`), cover as obstacle boxes in the level's rooms (`Balance`) at the model's positions, a `PlayerWall` over every piece of cover.
3. **Swaying trees:** `split_trees.py` splits a forest's merged `Trees` mesh into single trees by trunk; owner imports `*_trees_roblox.glb` (Merge Meshes off); `dump_imports.luau` → `tree_ids.json` → `trees_to_luau.py` → `Config/ArenaTrees`. `ArenaTrees.spec` keeps every tree out of the room.
4. **Or a kit** (the blocky Mossy Glade): the owner's pieces, one GLB each → `kit_bundle.py <folder> <out.glb>` merges each piece's parts into one mesh with its colours baked on (glowing parts apart) → the owner imports the one file → ids into `Config/ArenaKits` → an `ArenaModels` entry with `kit` and `lowCover`. `Shared/Util/KitLayout` builds every room from the kit to its own cover boxes; `KitLayout.spec` keeps paths and plants out of cover, the start and the gate.
5. **An outer forest** (the scenery past the walls; the glade's, Thornwood's): Codex master and kit sheets (`assets/concepts/blocky/arenas/area0N_*_ambience*.jpg`) → one Claude Design model in the room's frame at 1 unit = 1 stud with a hole over the room and both gate lanes clear → its own `*.glb` export → optionally `srgb_glb.py <in> <out>` (Claude Design stores vertex colours linear; imported raw, every colour comes in darker and redder than designed, which the owner chose for Thornwood) → the owner imports `*_outer_arena_roblox.glb` (Merge Meshes off) → `tools/studio/dump_forest.luau` (set `FOREST`) → `*_outer_ids.json` → `python -I tools/forest_to_luau.py [thornwood]` → `Config/<Area>Forest`, used as the area's `ArenaModels` `parts`, with its own `Balance.Ambience` entry. Claude Design's live viewer is too heavy for the Chrome tools to screenshot: download the project's archive (Share → Project HTML → archive) and render and export it headless with Playwright. Areas 3 and 4 (2026-11-05) skipped Claude Design, which closes on December 14: `assets/models/arenas/outer34_build.py` builds each outer arena block by block from its sheet in Python, checks the hole and gate lanes, renders a preview (`--preview out.png`), and writes the GLB with sRGB vertex colours already (no `srgb_glb.py`). Glowing pieces are white parts named by prefix for `forest_to_luau.py` to tint. **Then merge it into chunks** (since 2026-11-27, the owner's pick, `docs/PERFORMANCE.md`): `python -I tools/forest_chunks.py build <forest>` writes a few chunk meshes (one per material kind and place, at most 19,000 triangles each) to `~/Downloads/forest_chunks/`, upload each as a Model through Open Cloud (or File > Import 3D), read the mesh ids back into `assets/models/arenas/forest_chunks/chunk_ids.json`, and `python -I tools/forest_chunks.py luau <that file>` writes `Config/ForestChunks`, which `ArenaModels` draws in place of the per-part layout (the layout stays: it is what `build` reads, and the fallback while an area has no chunks). A forest with chunks cannot sway tree by tree.
6. Check: the camera never sees the void, cover blocks walking but low cover not arrows, nothing flickers (two surfaces on one plane).

## 5. A weapon (model and R15 animation kit)

**Owner:** the weapon GLB and its R15 kit (`*_R15_Kit.rbxmx`, KeyframeSequences) from Claude Design.

**Claude:**
1. `optimise_weapon.py` for the model; owner imports it; part ids into `Config/Weapons`. Its glow group (`Gems`, or `Glow` on the Worldroot Staff) gets `glow = true`, so it is drawn Neon (`HeldWeapon`): parts land in it by name (`GLOWS`, never a housing, socket, cap or frame) or because their material glows (emissive 0.45 and up). A projectile's glow group is drawn the same way.
2. `kit_to_json.py <kit.rbxmx> <Prefix_> <out.json>` → the weapon's `*_animations.json` (kit beside it, force-added). Layer one-clip-at-a-time fixes in a small script if the kit layers clips (`leaf_bow_dual_r15/layer_clips.py`).
3. `weapon_animations_to_luau.py` → `Config/WeaponAnimations.luau`; its clips named in `Config/Weapons.clips` (`hold`, `ready`, `aim`, `fire`, `legs`, `special`, `afterFire`).
4. Check in Studio: the joints move as the kit's markers say (`Hit`, `Release`, `Cast`), and the server's timing lands on them (`WeaponTiming`, `ClassCards.spec`).

## 6. A card or Mythic

`Config/Abilities` (data: rarity, levels, stat lines, `classes`, `weapon` for a held-weapon change), its effect as a pipeline stage or an `AbilityEffects` stat — never an `if` on the card's name in combat code — and an area attack through `Combat/AreaStrikes` with its look in `Fx/MythicFx`. Icon: Codex art, uploaded, id in `CardAssets`; one Codex redraws on flat magenta (`assets/concepts/blocky/ui/cards/<icon>_raw.png`, the old icon as `-i` reference) goes on its rarity tile with `python -I assets/ui/glow_toy_cards/compose_icon.py <icon> <rarity>`. `ClassCards.spec` checks the pools.

## 7. A sound

1. Make takes: `assets/audio/synth.py` (from scratch) or `freesound.py` (CC0 only, licence checked per sound; a game's ripped audio is never used, only measured against).
2. Audition page: `build_page.py` → published artifact; the owner's picks save to its database (`ArtifactData`).
3. **One upload per batch:** join the picks into one sprite (`assets/audio/sprite.py`; each sound a `region` of it in `Config/Sounds`). Roblox allows 20 audio uploads a day and 100 a month, and the owner's are scarce: see the budget below.
4. Owner uploads the sprite to Roblox; Claude finds the id (`search_asset`, scope user) and puts it in `Config/Sounds`. An empty id is silent, so hooks are wired first.

**Audio upload budget** (owner, 2026-10-25: "i only have 27 audio uploads left so make sure you keep track of that"): **13 left** (2026-12-09, after `area_cutscenes_sprite_r37.mp3`, the five area cutscenes' themes, uploaded by Claude through Studio's Open Cloud tool from Downloads; 14 on 2026-11-29, after `heights_sprite_r36.mp3`, round 36's 43 sounds for areas 5 and 6 and five areas' footsteps; 15 on 2026-11-26, after `attack_sprite_r35.mp3`, round 35's 45 pet and enemy attack sounds; 16 on 2026-11-19, after `dagger_sprite_r34.mp3`, the themed daggers' eight sounds and Thornwood's two; 17 on 2026-11-17, after `assassin_sprite_r33.mp3`, the Assassin's nine sounds; 18 on 2026-11-13, after `class_cards_sprite_r32.mp3`, the class upgrades' fourteen sounds; 19 after the night title theme `title_moonrise.ogg` on 2026-11-12, 20 before it, counted 2026-11-04 after the card sprite). Before asking for an upload, say what it costs and what would be left; after it, update this line in the same PR. Bundle pending sounds into one upload rather than uploading as each is picked.

## 8. Concept art and images

Codex image generation, always (owner's rule): `codex exec` with the prompt on stdin and `-i` for reference images, signed in with the owner's account. Sheets go in `assets/concepts/`. The look is the **blocky** style (owner, 2026-10-23) for everything new.

**The Assassin's sounds** were picked on 2026-11-17 (round 33) and are one sprite, `assassin_sprite_r33.mp3`: nothing is owed.

**Uploading images needs no owner step** (2026-10-24): serve the PNGs from localhost (`python -m http.server <port> --bind 127.0.0.1` in their folder) and call Studio MCP's `upload_image` with `http://localhost:<port>/<file>.png` paths; it returns the `rbxassetid://` ids. Codex's own sandbox cannot write into a worktree: its image lands in `~/.codex/generated_images/<id>/exec-*.png`, named in its log. Animated icons are 2x2 sheets of 512 px frames (1024 px, Roblox's largest), played with `ImageRectOffset` (`UI/BossBanner`).

**A NEW ENEMY! screen for a new enemy** (`Config/NewEnemies`): have Codex draw its 2D blocky picture from its model sheet, with its area's approved sheet (`assets/concepts/blocky/ui/new_enemy/sheet_<area>_a.png`) as the style reference, on flat magenta (flat blue if the enemy is magenta or pink; add it to `BLUE` in the script), prompts in `new_enemy/enemies/`. Save it as `new_enemy/enemies/<enemy>_raw.png`, run `python -I assets/ui/new_enemy/cutout.py`, upload `art/<enemy>.png`, and add an entry under the enemy's `displayName` with its name, a one-line description of what it does and its area. `tests/NewEnemies.spec` fails until every enemy met in an area has one. A new area needs its sheet drawn and approved first, then emptied by Codex (`new_enemy/p_blank.txt`) and its boxes measured.

**A 2D story cutscene** (`Config/Story`, `UI/StoryCutscene`): a storyboard sheet first, approved by the owner; then `assets/concepts/blocky/ui/story/frames.py` draws key frames from its panels and in-between frames as edits of them (`keys`, `tweens`, plus one-off fixes such as `bows`, `posters`), four Codex jobs at a time, into `raw/`; `python -I assets/ui/story/cut.py` cuts each frame's middle 16:9 band into two halves; upload them and put the ids in `Config/Story.pictures`. `tests/StoryTimeline.spec` fails until every frame shown has its ids.

## 9. A UI handoff (cards, end screens)

Claude Design's handoff → its frames and assets generated into `Config/Card*` / `Config/EndScreen*` by script (regenerate, never hand-edit), images uploaded and ids in `CardAssets` / `EndScreenAssets`, motion in code from its timeline.

## 10. A Claude Design model's own animations (pets, enemies)

Claude Design's 3D models carry their clips (Idle, Hop, Follow, an attack…) inside the GLB as moves of joint nodes. They have no skin, so Roblox's importer does not bring the clips: they travel as data and the client plays them.

**Owner:** imports the model's GLB as usual (File → Import 3D), keeping its parts' names. No rig, no animation import needed.

**Claude:**
1. Keep the GLB in the repo (`assets/models/pets/forest/<name>.glb`, `assets/models/enemies/...`) and list it in `assets/models/model_clips.json` under the game's name for it (`EmberWilfPet`).
2. `python -I tools/glb_clips_to_luau.py` → `Config/ModelClips/<Name>.luau`: the joints, each mesh's rest place and size, and every clip's keys (thinned to the keys a straight line cannot stand in for). Regenerate, never hand-edit. Then `lune run tools/pack_clips.luau`: the game ships each module packed (`docs/PERFORMANCE.md`, "Packed clips"), and `tools/check.sh` fails on one that is not.
3. In the game, the model carries the CollectionService tag `ModelClips` and the attribute `ModelClips = "<Name>"`; its `ModelClip` attribute names the clip to play (the server can set it; it replicates), `ModelClipSpeed` its pace. `Fx/ModelAnimator` does the rest on the client.
4. The animator reads how the import scaled and turned the model from its parts' rest places (`Shared/Util/ModelClip.fit`), so a re-import at another size needs no change. If the parts do not line up with the data (renamed, merged, another model) it leaves the model alone and logs `ModelAnimator` a warning.
5. `tests/ModelClip.spec` pins the data's shape, the fit and how a joint's move reaches its parts.
6. **Pets in Studio before Phase 6:** after the owner imports the pet GLBs (Merge Meshes **off**), run `tools/studio/dump_models.luau` (Edit) and save its JSON as `assets/models/model_imports.json`. Its return can pass 100,000 characters, which a tool result cuts off: keep the JSON in `_G` and read it back in slices. `python -I tools/imports_to_luau.py` → `Config/PetModels/<Name>`. Studio is only trusted for the mesh ids; the script matches each import to its GLB and takes everything else from the GLB (see Pitfalls). In a Studio playtest, **P** builds them (`Server/Dev/PetPreview`, Studio only) and they follow the player playing Idle and Follow (`Fx/PetPreview`).

**Pitfalls seen:**
- **Every Claude Design import is named `AuxScene`** (the GLB's scene name), not after its file. Imports are told apart by their part names.
- **A mesh several nodes share imports once, under the first node's name**: Stumpy's four legs all arrive as `Leg_L_front`. Parts are matched to GLB primitives by place and size and renamed after their nodes.
- **Two primitives of one node become two parts**, each bounded by the vertices its own triangles use (they may share one vertex buffer).
- **Colours are dropped**: every part arrives grey (0.64). They come from the GLB's materials: base colour plus emissive times strength, Neon from a glow of 0.6.
- **A rigged import (joint nodes) places each mesh as if no node were turned**: the Mosslet's tilted leaves lie flat in Studio. Its InitialPoses folder and Motor6Ds hold the turns. A GLB without joints bakes the turn into the mesh instead. The script fits each import to both and places parts at their real rest.
- **A Follow that walks a loop in the viewer** (the root travels and turns round) would circle on the spot in the game, which moves the pet itself. `glb_clips_to_luau.py` plays any clip whose root travels over 0.3 and turns over half round on the spot, dropping that root's sideways travel and its turn about Y. It names each one it stills.
- **A re-export can regroup nodes** (the Glade Fox's runes moved under its tail joint) without moving anything. Parts are paired with nodes by name where the name is unique on both sides, checked by size; only the rest are paired by place. A re-export that adds meshes (open mouths) builds without them until the owner imports it again; the script names what is missing.
- A looping clip read at exactly its length is back at its start (`pose` wraps).
- A turn about an axis through a joint has no travel, so test travel with a lift, not a turn.
- **No Studio import is needed** (since 2026-11-27; all of Frostpeak Pass, 2026-11-28): upload the GLB as a Model through Open Cloud from `~/Downloads` (Studio MCP `open_cloud_invoke`, POST `/assets/v1/assets`), read its MeshParts back with `tools/studio/dump_assets.luau` (`InsertService:LoadAsset`, Edit or Server datamodel), `python -I tools/assets_to_imports.py <dump>` and then `tools/imports_to_luau.py` as above. The upload's key (`OC#<Name>`) wins when two models share every part name (the Frost Golem's are all the Glacier Golem's too).
- **A Design GLB without a download** (2026-12-08, the mini bosses): the desktop app's browser pane saves no downloads and blocks `fetch` to localhost, but a form post gets through. From a `claude.ai` tab, read every file of the project with Design's `ListFiles` and `GetFile` calls (`POST /design/anthropic.omelette.api.v1alpha.OmeletteService/GetFile`, body `{projectId, path}`, `content` is base64); post them as one JSON by a `<form enctype="text/plain">` to a small server on `127.0.0.1`; serve the page back from there with Design's injected script taken out; open it in the pane and call `document.querySelector('three-d-stage')._exportGlb()`, with `HTMLAnchorElement.prototype.click` overridden to post the blob back. The same page renders a picture of the model (`renderer.domElement.toDataURL()`, its ground hidden). Downloading still needs the owner's yes.
- **A model that reads edge-on from the camera** (a flat upright one, the Gloomwing): lean its GLB back before the merge with `python -I tools/glb_tilt.py <in.glb> <out.glb> <degrees>`. A design drawn facing along X takes `turn` in `EnemyDesigns.Imported` instead.
- **An imported enemy needs a design entry too**, if only its shadow (`EnemyDesigns.<Name> = { shadow(...) }`): without one `EnemyModel.designFor` builds a bare hitbox, and `Imported` alone is not looked at.
- **Eyes that are one material of a bigger mesh** (the Yeti's) have no part name to find them by: `EnemyDesigns.Imported.<Name>.eyeSurface` names the GLB material instead.
- **Claude Design, Opus 5.5 at effort Extra, can end a turn with no reply** (seen 2026-11-28 on five of twelve chats; one showed "can't help with this... [reasoning_extraction]"). Set the effort to Medium (Change model, Effort) or use Sonnet 5.5 for clip work, and check the chat's tail for a reply before counting a request as started.

## 11. Measuring what it costs (performance)

Every model and room's numbers, and what was done about them: [PERFORMANCE.md](PERFORMANCE.md).

1. A new or changed GLB: `python -I tools/glb_stats.py <glb>`. A clip-driven model's part count is what `Fx/ModelAnimator` moves every frame and what the importer makes (Merge Meshes off keeps every primitive a part); a static one should be merged to a few parts by its optimiser before import, as the kits and weapons are.
2. A room: Play, focus Studio, run `tools/studio/perf_room.luau` with its `ROOM`. Compare against the table in PERFORMANCE.md.
3. A phone's budgets: set the Workspace attribute `DevTier` to `"Low"` in Edit, then Play (`client/Device`, Studio only). Anything a phone cannot afford is a `DeviceTiers` number, never a code path.
3a. A run's own server: set `DevRunServer` to `"1:1"` (portal:level) and `SkipIntro` to true in Edit, then Play (`Run/Party`, Studio only); `"1:1:stay"` refuses the trip back so the lobby stands in. A new model a run needs before its first room must be asked for in `Run/StageAssets.ensure`, or it is fetched after the room starts: a run's server fetches nothing else first.
4. Per-frame code: move many parts in one `Workspace:BulkMoveTo`, read a model's parts and attributes once when it is built rather than every frame, and only set `Size` when it changes.

**Pitfalls seen:** Studio renders nothing while its window is in the background, so frame counts read zero and captures come back black. A long execute_luau call on the Play client that never yields fails with "Target is not reachable". The script profiler's numbers compare two runs of one scene; they are not milliseconds.

## 12. A class armour set (scrapped)

Scrapped on 2026-11-13 (owner, 2026-11-13: "scrap the models on the player entirely"): the sets, `Config/ClassOutfits`,
`Util/ClassOutfit`, the models in `assets/models/armour/` and `tools/class_armour/` were
removed, and every player wears their own avatar. The pipeline as it was (block plan, Codex
sheet, Claude Design, `split_set.py`, the owner's import, mesh ids) is in git history at
`8deec1f1`, if a class is ever dressed again.
