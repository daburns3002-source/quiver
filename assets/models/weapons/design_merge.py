"""Merge a Claude Design weapon's voxel parts one mesh a colour (the Mooring
Bow, 2026-12-06: Tripo refused it, so it was built in Design).

A Design model is dozens of small boxes, each its own node; held as they are
that is dozens of parts in a player's hand. A weapon has no clips, so every
box rides the model's root: every primitive wearing the same GLB material
becomes one mesh under the root, as tools/merge_joints.py does per joint for
an enemy or a pet, with the same layer pass first (a grain strip or an algae
patch drawn flush on its plank is set a little apart, or the two tear).
Nothing moves or changes colour otherwise.

    python -I assets/models/weapons/design_merge.py <design.glb> <out.glb>

Then upload `out.glb` as a Model, read its parts back in Studio, and add
them to the area's skin_imports.json, each with its colour.
"""
import pathlib
import sys

import numpy as np

ROOT = pathlib.Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / "tools"))
import glb_clips_to_luau as glb  # noqa: E402
import merge_joints as mj  # noqa: E402


def main() -> None:
    source, target = pathlib.Path(sys.argv[1]), pathlib.Path(sys.argv[2])
    gltf, binary = glb.load(source)
    nodes = gltf["nodes"]
    parent = {c: i for i, n in enumerate(nodes) for c in n.get("children", [])}
    rest = {i: glb.local_trs(n) for i, n in enumerate(nodes)}
    world = {}

    def world_of(i):
        if i not in world:
            m = glb.affine(*rest[i])
            world[i] = world_of(parent[i]) @ m if i in parent else m
        return world[i]

    roots = gltf["scenes"][gltf.get("scene", 0)]["nodes"]
    if len(roots) != 1:
        sys.exit(f"{source.name}: {len(roots)} root nodes; expected the one model root")
    root = roots[0]
    mats = gltf.get("materials", [])
    groups, alone = {}, []
    for i, n in enumerate(nodes):
        if "mesh" not in n:
            continue
        flat = np.linalg.norm(world_of(i)[:3, :3], axis=0).min() < mj.ZERO
        for k, prim in enumerate(gltf["meshes"][n["mesh"]]["primitives"]):
            mi = prim.get("material")
            textured = mi is not None and "baseColorTexture" in mats[mi].get("pbrMetallicRoughness", {})
            if flat or textured:
                alone.append((i, k))
            else:
                groups.setdefault((root, mi), []).append((i, k))
    before = sum(len(m) for m in groups.values()) + len(alone)
    after = len(groups) + len(alone)
    apart, moved, left, close = mj.set_apart(source, False)
    mj.write(source, target, gltf, binary, nodes, world_of, groups, alone, apart)
    print(f"{source.name}: {before} -> {after} parts, layers: {len(close)} close, "
          f"{moved} faces set apart, {left} left; wrote {target}")
    for (_, mi), members in sorted(groups.items(), key=lambda kv: kv[0][1] if kv[0][1] is not None else -1):
        name = mats[mi].get("name", mi) if mi is not None else "plain"
        print(f"    {name}: {len(members)}")


if __name__ == "__main__":
    main()
