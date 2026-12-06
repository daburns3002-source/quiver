"""Bundle an area portal (Claude Design GLB) into one GLB for a single upload,
as `gate_bundle.py` does for the Endless Rift Gate:

    uv run --with trimesh --with numpy --with scipy --with networkx --with pillow \
        python -I portal_bundle.py <portal.glb> <out.glb> <Name> [height]

- `<Name>`: the frame, drawn as it is.
- `<Name>_Glow`: what glows in the build (a material with an emissive colour:
  lava cracks, embers, crystals, wisps), drawn Neon.

The build's vortex is left out (a node under `Vortex`, or a material named
`vortex...`): the game draws every portal's vortex from a sheet
(`Config/Lobby.portalVortex`), recoloured per area. Its colours are printed,
sRGB, darkest first, for that sheet. Each part's colour is baked onto its
vertices (Roblox draws vertex colours), sRGB as Roblox reads them.

Prints each mesh's size and its middle in studs (the portal is `height` tall,
16 by default) from the middle of the portal's foot, turned as the upload
turns it (checked by LoadAsset, 2026-12-05):
`Config/Lobby.portalModels[<area>].parts`.
"""
import pathlib
import sys

import numpy as np
import trimesh

SRC, OUT, NAME = pathlib.Path(sys.argv[1]), pathlib.Path(sys.argv[2]), sys.argv[3]
HEIGHT = float(sys.argv[4]) if len(sys.argv) > 4 else 16.0


def to_srgb(c: np.ndarray) -> np.ndarray:
    lin = c[:3].astype(float) / 255
    srgb = np.where(lin <= 0.0031308, lin * 12.92, 1.055 * np.power(lin, 1 / 2.4) - 0.055)
    return np.append((srgb * 255).round().clip(0, 255), c[3]).astype(np.uint8)


def colour_of(geometry) -> np.ndarray:
    material = getattr(geometry.visual, "material", None)
    for attr in ("baseColorFactor", "main_color", "diffuse"):
        value = getattr(material, attr, None)
        if value is not None:
            c = np.asarray(value, dtype=float).ravel()[:4]
            if c.max() <= 1.0:
                c = c * 255
            if len(c) == 3:
                c = np.append(c, 255)
            return c.clip(0, 255).astype(np.uint8)
    return np.array([200, 200, 200, 255], dtype=np.uint8)


def material_of(geometry):
    return getattr(geometry.visual, "material", None)


def glows(geometry) -> bool:
    emissive = getattr(material_of(geometry), "emissiveFactor", None)
    return emissive is not None and float(np.max(emissive)) > 0.05


scene = trimesh.load(SRC, force="scene")
parents = scene.graph.transforms.parents


def lineage(node: str) -> list[str]:
    names = []
    while node is not None:
        names.append(str(node))
        node = parents.get(node)
    return names


groups: dict[str, list] = {NAME: [], NAME + "_Glow": []}
vortex: dict[str, np.ndarray] = {}
dropped = 0
for node in scene.graph.nodes_geometry:
    transform, name = scene.graph[node]
    source = scene.geometry[name]
    material = str(getattr(material_of(source), "name", "") or "")
    if any(n.startswith("Vortex") for n in lineage(node)) or material.lower().startswith("vortex"):
        dropped += 1
        vortex[material] = to_srgb(colour_of(source))[:3]
        continue
    g = source.copy()
    g.apply_transform(transform)
    g.visual = trimesh.visual.ColorVisuals(g, vertex_colors=np.tile(to_srgb(colour_of(source)), (len(g.vertices), 1)))
    groups[NAME + "_Glow" if glows(source) else NAME].append(g)

whole = trimesh.util.concatenate([g for parts in groups.values() for g in parts])
lo, hi = whole.bounds
shift = -np.array([(lo[0] + hi[0]) / 2, lo[1], (lo[2] + hi[2]) / 2])
scale = HEIGHT / (hi[1] - lo[1])
print(f"left out {dropped} vortex meshes; build units to studs x{scale:.4f}")
for material, colour in sorted(vortex.items(), key=lambda kv: int(kv[1].sum())):
    print(f"   vortex colour {material}: {colour.tolist()}")
bundle = trimesh.Scene()
for label, parts in groups.items():
    if not parts:
        print(label, "EMPTY")
        continue
    mesh = trimesh.util.concatenate(parts)
    mesh.apply_translation(shift)
    bundle.add_geometry(mesh, node_name=label, geom_name=label)
    a, b = mesh.bounds
    size = np.round((b - a) * scale, 3).tolist()
    # as the upload turns it (180 degrees about Y, as Import 3D does)
    middle = np.round((a + b) / 2 * scale * np.array([-1, 1, -1]), 3).tolist()
    print(f"{label}: {len(mesh.faces)} triangles, size {size}, middle {middle}")
bundle.export(OUT)
print("wrote", OUT)
