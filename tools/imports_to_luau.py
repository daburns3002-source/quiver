"""Turn the owner's Studio imports of Claude Design models into
src/shared/Config/PetModels/<Name>.luau (a GLB under assets/models/pets/)
or src/shared/Config/ImportedModels/<Name>.luau (any other: a boss, an
enemy), so the game can rebuild each from its mesh ids (the way enemy
meshes are built) and play its clips.

    python -I tools/imports_to_luau.py           # writes; keeps modules it did not write
    python -I tools/imports_to_luau.py --prune   # and deletes those

Reads assets/models/model_imports.json, the output of
tools/studio/dump_models.luau, and the GLBs named in
assets/models/model_clips.json. Studio is only trusted for the mesh ids;
everything else comes from the GLB, because the importer loses it:

- Every Claude Design GLB imports as "AuxScene", so each import is matched
  to its GLB by its parts' names.
- A mesh used by several nodes imports once, named after the first, so
  Stumpy's four legs all arrive as "Leg_L_front". Each part is matched to
  its GLB primitive by where it sits and how big it is, and takes that
  node's name (the name Config/ModelClips keys on).
- Colours live in the GLB's materials, which the importer drops (every part
  arrives grey). Each part takes its material's colour, glow and alpha.
- A rigged import (a GLB with joint nodes) places each mesh as if no node
  were turned, so a tilted leaf arrives flat. Each part is placed at its
  real rest pose. A GLB without joints imports with the turn baked into the
  mesh, and is placed as imported.
- A part no bigger than Roblox's smallest size (0.001) was clamped to it: a
  boss's lash links rest at a thousandth of their size, tucked inside his
  arm, until a clip scales them up. A rigged import outside the pets takes
  such a part's true size from the GLB, so a clip grows it to the size it
  was drawn at. (Pets keep Studio's: their preview scales the whole model,
  which a size held aside would not follow.)

- Layers that lie in one plane are set apart (`separate_layers`): a design
  draws an eye on a face, a patch on a flank or a trim on an edge as a
  thin piece flush with what it lies on, or a thousandth or two of a stud
  proud of it. Flush, the two surfaces fight for the same pixels and the
  piece tears; a hair apart, it holds still at rest but flips as the model
  is posed, since a posed part's size is only rewritten every thousandth
  of a stud (`Fx/ModelAnimator`). Owner, 2026-12-05: "fix the clipping on
  everything", flickering patches on the models as they move. Each such
  piece's face is moved out until it clears what is under it by LAYER_GAP,
  stacks keeping their order; faces buried inside the model, which nobody
  sees, are left. Only a detail on something larger is moved, and never a
  joint's merged mesh, whose other faces would move with it: there
  tools/merge_joints.py runs this same pass on the pieces before it merges
  them, into the mesh (and marks the GLB, so this pass only reports on
  it). What is left is printed with `--verbose`; `--layers` only reports.
  Three things keep the pass from changing how a model looks (2026-12-05,
  after its first day stretched the Firefly Bun's pupils out of its eyes):
  the distances are studs as the game draws the model (`drawn_scale`: a
  pet stands 2 to 4 times its import's size, so a design's own 0.002 is
  already clear); two plates that meet edge to edge are not layers
  (LAYER_WIDTH: moving one stretches it in its own plane, to cure a strip
  a hair wide); and a pair counts by the design's geometry, not by what
  earlier moves made of it.

Writes one module per model found in both, each part holding its name, mesh
id, colour, material, transparency, size and place relative to the model's
pivot (12 CFrame components), in Roblox's frame: the importer turns a model
half round so its front faces -Z.
"""
import collections
import json
import pathlib
import re
import sys

import numpy as np

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import glb_clips_to_luau as glb  # noqa: E402

ROOT = pathlib.Path(__file__).resolve().parents[1]
DUMP = ROOT / "assets" / "models" / "model_imports.json"
MANIFEST = ROOT / "assets" / "models" / "model_clips.json"
CONFIG = ROOT / "src" / "shared" / "Config"
#: Pets (GLBs under this folder) go to PetModels; every other model to
#: ImportedModels, which also names each part's GLB material (`surface`),
#: for the colours a game flashes on it (a boss's gems, his eyes).
PET_GLBS = "assets/models/pets/"
OUT_PETS = CONFIG / "PetModels"
OUT_OTHERS = CONFIG / "ImportedModels"
#: A size at or under this on any axis was clamped to Roblox's smallest
#: part size, 0.001.
CLAMPED = 0.0011

#: The importer's turn: half round about Y (its own inverse).
TURN = np.diag([-1.0, 1.0, -1.0])
#: A part further than this from its primitive (studs, the worst axis of
#: centre plus size) means the import and the GLB disagree.
MATCH_TOLERANCE = 0.02
#: Glow (emissive times strength, linear) from which a part is Neon.
NEON_GLOW = 0.6
#: A pet's, lower: its designs draw their glowing eyes, ear tips and
#: crystals from about 0.44 (Ember Wilf's eyes 0.52, Stumpy's crystals 0.53,
#: Glimmerhorn's eye glows 0.45), and at 0.6 they came out flat (owner,
#: 2026-10-24: "make sure the pets glow where they need to in game").
PET_NEON_GLOW = 0.44
#: Two faces of different looks that face the same way, overlap, and lie
#: closer than LAYER_NEAR studs fight, and are moved apart to LAYER_GAP:
#: studs as the game draws the model (`drawn_scale`), which is where it was
#: measured. In Studio, 2026-12-05, from the run camera's 70 studs: flush
#: faces tear, and 0.001 studs apart they are already clean on a desktop.
#: The margins are for a phone's coarser depth and for a posed part, whose
#: size is only rewritten every thousandth of a stud.
LAYER_NEAR = 0.004
LAYER_GAP = 0.01
#: Closer than this the two are one plane to a depth buffer, whichever the
#: design's arithmetic left a hair in front (the Mossback Snail's moss
#: blocks sit 0.00002 apart): the smaller face is the detail and goes on
#: top. Half of what was measured clean.
LAYER_FLUSH = 0.0005
#: The least overlap that counts, as a share of the height squared, and how
#: far a face may lean from one of its part's own axes and still be moved by
#: sizing the part (past it the whole part is moved instead).
LAYER_AREA = 2e-4
LAYER_AXIS = 0.985
#: An edge is not a layer. Where the shared patch is under this across (a
#: share of the height: about a pixel and a half of a pet from the run
#: camera) and the upper part is deeper than that behind it, two plates
#: meet edge to edge: the Firefly Bun's pupil shares its eye's top edge, a
#: strip as wide as the plates are thick. Setting that apart stretched the
#: pupil half its height again out of the eye. A thin piece lying on a face
#: (a leaf's vein, a glint) is no deeper than the limit, and still counts.
LAYER_WIDTH = 0.02
#: A share of LAYER_NEAR taken off it, so that two faces a design set
#: exactly that far apart do not count on one side of a model and not on
#: the other by the last bit of a float.
LAYER_EDGE = 1e-3
#: Effects are gone in a blink and often see-through: left as designed.
LAYER_SKIP = ("Fx",)
#: Where a pet's drawn height is set (`local PET_HEIGHT = 2.4`).
PET_HEIGHT_IN = "src/client/Fx/PetPreview.luau"
#: A joint's merged mesh, by tools/merge_joints.py's name for one.
MERGED = "M_"
#: What tools/merge_joints.py writes in a GLB's `extras` once it has run the
#: layer pass on the model's pieces and put the moves into the mesh.
SET_APART = "layers_set_apart"


def num(v: float) -> str:
    r = round(float(v), 5)
    if r == 0:
        return "0"
    return f"{r:.5f}".rstrip("0").rstrip(".")


def nums(vs) -> str:
    return "{ " + ", ".join(num(v) for v in vs) + " }"


def lua_string(s: str) -> str:
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'


def positions(gltf, binary, index) -> np.ndarray:
    acc = gltf["accessors"][index]
    view = gltf["bufferViews"][acc["bufferView"]]
    start = view.get("byteOffset", 0) + acc.get("byteOffset", 0)
    stride = view.get("byteStride", 12)
    rows = np.frombuffer(binary, np.uint8, stride * (acc["count"] - 1) + 12, start)
    rows = np.lib.stride_tricks.as_strided(rows, (acc["count"], 12), (stride, 1))
    return np.ascontiguousarray(rows).view(np.float32).reshape(-1, 3).astype(float)


def used(gltf, binary, prim) -> np.ndarray:
    """The vertices a primitive's triangles use: primitives can share one
    vertex buffer, and each imports bounded by its own."""
    v = positions(gltf, binary, prim["attributes"]["POSITION"])
    if "indices" not in prim:
        return v
    acc = gltf["accessors"][prim["indices"]]
    view = gltf["bufferViews"][acc["bufferView"]]
    kind = {5121: np.uint8, 5123: np.uint16, 5125: np.uint32}[acc["componentType"]]
    start = view.get("byteOffset", 0) + acc.get("byteOffset", 0)
    return v[np.unique(np.frombuffer(binary, kind, acc["count"], start))]


def triangles(gltf, binary, prim) -> np.ndarray:
    """A primitive's triangles, (n, 3, 3), in its node's own space."""
    v = positions(gltf, binary, prim["attributes"]["POSITION"])
    if "indices" not in prim:
        return v[: len(v) // 3 * 3].reshape(-1, 3, 3)
    acc = gltf["accessors"][prim["indices"]]
    view = gltf["bufferViews"][acc["bufferView"]]
    kind = {5121: np.uint8, 5123: np.uint16, 5125: np.uint32}[acc["componentType"]]
    start = view.get("byteOffset", 0) + acc.get("byteOffset", 0)
    index = np.frombuffer(binary, kind, acc["count"], start).astype(int)
    return v[index[: len(index) // 3 * 3]].reshape(-1, 3, 3)


def to_srgb(c: float) -> float:
    c = min(max(c, 0.0), 1.0)
    return c * 12.92 if c <= 0.0031308 else 1.055 * c ** (1 / 2.4) - 0.055


def look(gltf, index):
    """A material's colour (sRGB), Roblox material, transparency, name and
    glow (emissive times strength)."""
    if index is None:
        return [1.0, 1.0, 1.0], "SmoothPlastic", 0.0, "", 0.0
    m = gltf["materials"][index]
    base = m.get("pbrMetallicRoughness", {}).get("baseColorFactor", [1, 1, 1, 1])
    strength = m.get("extensions", {}).get("KHR_materials_emissive_strength", {}).get("emissiveStrength", 1)
    glow = np.array(m.get("emissiveFactor", [0, 0, 0]), float) * strength
    colour = [to_srgb(c) for c in np.array(base[:3], float) + glow]
    material = "Neon" if glow.max() >= NEON_GLOW else "SmoothPlastic"
    alpha = base[3] if m.get("alphaMode") == "BLEND" else 1.0
    return colour, material, round(1 - alpha, 3), m.get("name", ""), float(glow.max())


def primitives(path: pathlib.Path):
    """Every mesh primitive: its node's name, how a baked and a rigged
    import would place it, and where it really rests (all in Roblox's
    frame, before the import's offset)."""
    gltf, binary = glb.load(path)
    nodes = gltf["nodes"]
    parent = {c: i for i, n in enumerate(nodes) for c in n.get("children", [])}
    cache = {}

    def world(i, turned):
        key = (i, turned)
        if key not in cache:
            t, q, s = glb.local_trs(nodes[i])
            m = glb.affine(t, q if turned else np.array([0, 0, 0, 1.0]), s)
            cache[key] = world(parent[i], turned) @ m if i in parent else m
        return cache[key]

    def turn_only(i):
        """The node's world turn from its rotations alone, ignoring scale.
        Only reached when a node rests at zero scale: an effect piece that
        starts shrunk to nothing until its clip grows it. There the scale
        divides out to nothing, so the turn has to come from the chain of
        rotations instead."""
        _, q, _ = glb.local_trs(nodes[i])
        m = glb.affine(np.zeros(3), q, np.ones(3))[:3, :3]
        return turn_only(parent[i]) @ m if i in parent else m

    out = []
    for i, n in enumerate(nodes):
        if "mesh" not in n:
            continue
        w, flat = world(i, True), world(i, False)
        for prim in gltf["meshes"][n["mesh"]]["primitives"]:
            v = used(gltf, binary, prim)
            baked = v @ w[:3, :3].T + w[:3, 3]
            rigged = v @ flat[:3, :3].T + flat[:3, 3]
            local_centre = (v.min(0) + v.max(0)) / 2
            # the turn a rigged import leaves out: the real world linear part
            # over the unturned one
            if abs(np.linalg.det(flat[:3, :3])) > 1e-12:
                spin = w[:3, :3] @ np.linalg.inv(flat[:3, :3])
                u, _, vt = np.linalg.svd(spin)
                spin = u @ vt
            else:
                # zero scale somewhere on the chain: see turn_only
                spin = turn_only(i)
            out.append(
                {
                    "node": n.get("name") or f"node{i}",
                    "baked": (TURN @ ((baked.min(0) + baked.max(0)) / 2), baked.max(0) - baked.min(0)),
                    "rigged": (TURN @ ((rigged.min(0) + rigged.max(0)) / 2), rigged.max(0) - rigged.min(0)),
                    "rest": (TURN @ (w @ np.append(local_centre, 1))[:3], TURN @ spin @ TURN),
                    "look": look(gltf, prim.get("material")),
                    "tris": (triangles(gltf, binary, prim) @ w[:3, :3].T + w[:3, 3]) @ TURN.T,
                }
            )
    return out


def match(parts, prims, mode):
    """Pairs each imported part with a primitive. A part whose name is its
    node's, once on each side, pairs by name and is checked by size alone:
    a GLB re-exported with its nodes regrouped under a turned joint rests
    where it did, but a rigged import of it would sit elsewhere. The rest
    pair by place and size, closest first. Returns the pairs, the import's
    offset and the worst distance."""
    seen = np.array([p["cframe"][:3] for p in parts], float)
    sizes = np.array([p["size"] for p in parts], float)
    centres = np.array([q[mode][0] for q in prims])
    extents = np.array([q[mode][1] for q in prims])
    part_count = collections.Counter(p["name"] for p in parts)
    prim_index = collections.defaultdict(list)
    for b, q in enumerate(prims):
        prim_index[q["node"]].append(b)
    named = {
        a: prim_index[p["name"]][0]
        for a, p in enumerate(parts)
        if part_count[p["name"]] == 1 and len(prim_index[p["name"]]) == 1
    }
    offset = np.median([seen[a] - centres[b] for a, b in named.items()], 0) if named else (
        np.median(seen, 0) - np.median(centres, 0)
    )
    rest_p = [a for a in range(len(parts)) if a not in named]
    rest_q = [b for b in range(len(prims)) if b not in named.values()]
    pairs = dict(named)
    for _ in range(2):
        pairs = dict(named)
        if rest_p:
            cost = np.abs(seen[rest_p][:, None, :] - centres[rest_q][None, :, :] - offset).max(2) + np.abs(
                sizes[rest_p][:, None, :] - extents[rest_q][None, :, :]
            ).max(2)
            order = np.dstack(np.unravel_index(np.argsort(cost, axis=None), cost.shape))[0]
            used_p, used_q = set(), set()
            for i, j in order:
                if i not in used_p and j not in used_q:
                    pairs[rest_p[i]] = rest_q[j]
                    used_p.add(i)
                    used_q.add(j)
        offset = np.median([seen[a] - centres[b] for a, b in pairs.items()], 0)
    worst = max(
        (0 if a in named else np.abs(seen[a] - centres[b] - offset).max()) + np.abs(sizes[a] - extents[b]).max()
        for a, b in pairs.items()
    )
    return pairs, offset, worst


def overlap(a, b):
    """The area two triangles share, its middle and its corners, both
    triangles given in one plane's 2D frame."""

    def ccw(t):
        x = (t[1][0] - t[0][0]) * (t[2][1] - t[0][1]) - (t[1][1] - t[0][1]) * (t[2][0] - t[0][0])
        return t if x > 0 else t[::-1]

    poly = [tuple(p) for p in ccw(a)]
    cutter = ccw(b)
    for i in range(3):
        p1, p2 = cutter[i], cutter[(i + 1) % 3]
        if not poly:
            return 0.0, (0.0, 0.0), []

        def side(p):
            return (p2[0] - p1[0]) * (p[1] - p1[1]) - (p2[1] - p1[1]) * (p[0] - p1[0])

        kept = []
        for j, cur in enumerate(poly):
            nxt = poly[(j + 1) % len(poly)]
            sc, sn = side(cur), side(nxt)
            if sc >= 0:
                kept.append(cur)
            if (sc > 0 and sn < 0) or (sc < 0 and sn > 0):
                t = sc / (sc - sn)
                kept.append((cur[0] + t * (nxt[0] - cur[0]), cur[1] + t * (nxt[1] - cur[1])))
        poly = kept
    if len(poly) < 3:
        return 0.0, (0.0, 0.0), []
    area = abs(sum(poly[j][0] * poly[(j + 1) % len(poly)][1] - poly[(j + 1) % len(poly)][0] * poly[j][1] for j in range(len(poly)))) / 2
    return area, (sum(q[0] for q in poly) / len(poly), sum(q[1] for q in poly) / len(poly)), poly


def across(points) -> float:
    """How wide a flat patch is the narrow way: its reach along the second
    of its own two directions (a strip's width, whichever way it runs)."""
    points = np.array(points, float)
    if len(points) < 3:
        return 0.0
    centred = points - points.mean(0)
    _, _, axes = np.linalg.svd(centred, full_matrices=False)
    reach = centred @ axes[1]
    return float(reach.max() - reach.min())


#: Any way that lies in no face of a blocky model, for `buried`'s count.
SKEW = np.array([0.5377, 0.6831, 0.4939]) / np.linalg.norm([0.5377, 0.6831, 0.4939])


def buried(point, shapes) -> bool:
    """Whether `point` is inside one of the parts: a line from it crosses
    that part's skin an odd number of times. A face there is never seen
    (the back of an eye set into a head), so nothing on it can flicker."""
    for tris in shapes:
        a = tris[:, 0]
        e1, e2 = tris[:, 1] - a, tris[:, 2] - a
        h = np.cross(SKEW, e2)
        det = (e1 * h).sum(1)
        ok = np.abs(det) > 1e-12
        inv = np.where(ok, 1.0 / np.where(ok, det, 1.0), 0.0)
        t0 = point - a
        u = (t0 * h).sum(1) * inv
        q = np.cross(t0, e1)
        v = (q @ SKEW) * inv
        t = (e2 * q).sum(1) * inv
        if int((ok & (u >= 0) & (v >= 0) & (u + v <= 1) & (t > 1e-9)).sum()) % 2 == 1:
            return True
    return False


def close_layers(shapes, looks, gap, least, narrow=0.0, rest=None, flush=None):
    """Every pair of parts with faces that face the same way, overlap by
    `least` or more and lie nearer than `gap`: (under, over, normal key,
    normal, how far apart, shared area, whether the upper face is the
    smaller, how wide the shared patch is). `shapes` is each part's
    triangles; parts that look the same are not compared (nothing shows).
    A pair that meets edge to edge is left out (see LAYER_WIDTH): its patch
    is under `narrow` across and the upper part is deeper than that behind
    it, both measured on the parts as they were drawn (`rest`, the shapes
    before any move: a plate whose face was moved out is thicker, and its
    edge wider, than the design's)."""
    rest = shapes if rest is None else rest
    flush = gap * 1e-3 if flush is None else flush
    tris = np.concatenate(shapes)
    drawn = np.concatenate(rest)
    owner = np.concatenate([np.full(len(t), i) for i, t in enumerate(shapes)])
    n = np.cross(tris[:, 1] - tris[:, 0], tris[:, 2] - tris[:, 0])
    area = np.linalg.norm(n, axis=1) / 2
    keep = area > least * 1e-3
    tris, owner, n, area, drawn = tris[keep], owner[keep], n[keep], area[keep], drawn[keep]
    n = n / (2 * area)[:, None]
    d = (n * tris[:, 0]).sum(1)
    nq = np.round(n * 40).astype(int)
    dq = np.floor(d / gap).astype(int)
    buckets = collections.defaultdict(list)
    for i in range(len(tris)):
        buckets[(nq[i][0], nq[i][1], nq[i][2], dq[i])].append(i)
    found = collections.defaultdict(lambda: [0.0, None, 0.0, 0.0, None])
    patch = collections.defaultdict(list)
    moved_any = rest is not shapes
    part_area = collections.defaultdict(float)
    for i in range(len(tris)):
        part_area[(owner[i], nq[i][0], nq[i][1], nq[i][2])] += area[i]
    for (qx, qy, qz, q), first in buckets.items():
        group = np.array(first + buckets.get((qx, qy, qz, q + 1), []))
        if len(set(owner[group])) < 2:
            continue
        nn = n[first[0]]
        u = np.cross(nn, [1.0, 0, 0] if abs(nn[0]) < 0.9 else [0, 1.0, 0])
        u /= np.linalg.norm(u)
        w = np.cross(nn, u)
        flat = np.stack([(tris[group] * u).sum(2), (tris[group] * w).sum(2)], axis=2)
        flat_drawn = np.stack([(drawn[group] * u).sum(2), (drawn[group] * w).sum(2)], axis=2) if moved_any else flat
        lo, hi = flat.min(1), flat.max(1)
        order = np.argsort(lo[:, 0])
        for at, a in enumerate(order):
            for b in order[at + 1 :]:
                if lo[b, 0] >= hi[a, 0]:
                    break
                ia, ib = group[a], group[b]
                if owner[ia] == owner[ib] or lo[b, 1] >= hi[a, 1] or lo[a, 1] >= hi[b, 1]:
                    continue
                if abs(d[ia] - d[ib]) >= gap * (1 - LAYER_EDGE) or looks[owner[ia]] == looks[owner[ib]]:
                    continue
                shared, middle, corners = overlap(flat[a], flat[b])
                if shared <= 0:
                    continue
                under, over = (ia, ib) if d[ia] <= d[ib] else (ib, ia)
                entry = found[(owner[under], owner[over], qx, qy, qz)]
                entry[0] += shared
                if moved_any:
                    corners = overlap(flat_drawn[a], flat_drawn[b])[2]
                patch[(owner[under], owner[over], qx, qy, qz)] += [u * x + w * y for x, y in corners]
                entry[1] = nn
                # how far apart, and where, at the pair's largest overlap
                if entry[4] is None or shared > entry[3]:
                    entry[2], entry[3] = abs(d[ia] - d[ib]), shared
                    entry[4] = u * middle[0] + w * middle[1] + nn * (d[over] + gap * 0.25)
    pairs = []
    for (under, over, qx, qy, qz), (shared, nn, apart, _, outside) in found.items():
        if shared < least:
            continue
        wide = across(patch[(under, over, qx, qy, qz)])
        if buried(outside, shapes):
            continue
        key = (qx, qy, qz)
        smaller = part_area[(over, *key)] <= part_area[(under, *key)]
        if apart < flush and not smaller:
            # flush: the smaller face is the detail, and goes on top
            under, over, smaller = over, under, True
        if wide < narrow:
            reach = rest[over].reshape(-1, 3) @ nn
            if reach.max() - reach.min() > narrow:
                continue  # an edge, not a layer
        pairs.append((under, over, key, nn, apart, shared, smaller, wide))
    return pairs


def shift(points, move):
    """`points` after one of `separate_layers`' moves: a face moved out by
    sizing its part along one of the part's own axes (the far face stays,
    what lies between follows in proportion), or the whole part moved."""
    _, way, amount, centre, half = move
    if half is None:
        return points + way * amount
    reach = ((points - centre) @ way) / half
    return points + (np.clip(reach, -1, 1) + 1)[..., None] / 2 * amount * way


def drawn_scale(pet: bool, height: float) -> float:
    """How many times larger than its import the game draws a model. A pet
    is scaled until it stands PET_HEIGHT tall (Fx/PetPreview); anything else
    is taken as drawn at its import's size, which leaves its layers the
    widest gaps (enemies are scaled up to their hitboxes)."""
    if not pet or height <= 0:
        return 1.0
    source = (ROOT / PET_HEIGHT_IN).read_text(encoding="utf-8")
    found = re.search(r"local PET_HEIGHT = ([0-9.]+)", source)
    if not found:
        raise SystemExit(f"no PET_HEIGHT in {PET_HEIGHT_IN}: how tall is a pet drawn?")
    return float(found.group(1)) / height


def separate_layers(rows, shapes, height, report=None, moves=None, drawn=1.0):
    """Moves faces apart until no two of different looks lie closer than
    the gap (see LAYER_GAP). `rows` are the parts as written (size and
    cframe, changed in place), `shapes` their triangles in the same frame.
    Returns how many faces were moved and how many pairs are still close.
    `moves`, a list, is given every move in order, as `shift` takes them
    (the row's index first), for a caller that moves the mesh itself.
    `drawn` is how many times larger than this the game draws the model
    (`drawn_scale`): the gap is in studs as drawn."""
    gap, near, flush = LAYER_GAP / drawn, LAYER_NEAR / drawn, LAYER_FLUSH / drawn
    least = LAYER_AREA * height * height
    narrow = LAYER_WIDTH * height
    looks = [(tuple(round(c, 3) for c in r["color"]), r["material"], r["transparency"]) for r in rows]
    shapes = [np.array(s, float) for s in shapes]
    rest = list(shapes)
    moved = 0
    for _ in range(5):
        pairs = close_layers(shapes, looks, near, least, narrow, rest, flush)
        if report is not None and not moved:
            report.extend((rows[u]["name"], rows[o]["name"], apart, shared, wide) for u, o, _, _, apart, shared, _, wide in pairs)
        if not pairs:
            break
        # how far each (part, facing) must rise: over >= under + what is missing
        lift = collections.defaultdict(float)
        normal = {}
        for _ in range(12):
            changed = False
            for under, over, key, nn, apart, _, smaller, _ in sorted(pairs, key=lambda p: p[4]):
                if not smaller or rows[over]["name"].startswith(MERGED):
                    # only a detail on something larger is moved, and never a
                    # joint's merged mesh (tools/merge_joints.py), whose other
                    # faces would move with it: see `left` below
                    continue
                want = lift[(under, key)] + gap - apart
                if want > lift[(over, key)] + 1e-9 and want <= gap * 4:
                    lift[(over, key)], normal[(over, key)], changed = want, nn, True
            if not changed:
                break
        if not any(amount > 0 for amount in lift.values()):
            break  # what is close cannot be moved: see `left` below
        for (index, key), amount in lift.items():
            if amount <= 0:
                continue
            nn = normal[(index, key)]
            row = rows[index]
            cf = list(row["cframe"])
            turn = np.array(cf[3:12], float).reshape(3, 3)
            own = turn.T @ nn
            axis = int(np.argmax(np.abs(own)))
            if abs(own[axis]) >= LAYER_AXIS:
                # along one of the part's own axes: that face alone moves
                way = turn[:, axis] * np.sign(own[axis])
                size = list(row["size"])
                centre = np.array(cf[:3], float)
                move = (index, way, amount, centre, size[axis] / 2)
                size[axis] += amount
                row["size"] = size
                cf[:3] = list(centre + way * amount / 2)
            else:
                move = (index, np.array(nn, float), amount, None, None)
                cf[:3] = list(np.array(cf[:3], float) + nn * amount)
            shapes[index] = shift(shapes[index], move)
            if moves is not None:
                moves.append(move)
            row["cframe"] = cf
            moved += 1
    left = close_layers(shapes, looks, near, least, narrow, rest, flush)
    if left and "--verbose" in sys.argv:
        print(f"    {len(left)} layers still close, the worst {min(p[4] for p in left):.4f} apart")
        for under, over, key, _, apart, shared, _, wide in sorted(left, key=lambda p: -p[5])[:6]:
            print(f"      {rows[under]['name']} under {rows[over]['name']} facing {tuple(int(k) for k in key)}: {apart:.4f} apart over {shared:.4f}, {wide:.4f} across")
    return moved, len(left)


def render(key, scene, mode, rows, surfaces=False) -> str:
    lines = [
        "--!strict",
        "--[[",
        f"\t{key} as the owner imported it ({scene}, a {mode} import). Generated",
        "\tby tools/imports_to_luau.py from tools/studio/dump_models.luau's output",
        "\tand the GLB; regenerate after a re-import, never hand-edit.",
        "",
        "\tEach part: its GLB node's name (which Config/ModelClips keys on), mesh",
        "\tand texture ids, colour, material, transparency, size, and its rest",
        "\tplace relative to the model's pivot (12 CFrame components)"
        + (", and the name of its GLB material (`surface`)." if surfaces else "."),
        "]]",
        "",
        "return table.freeze({",
    ]
    for r in rows:
        lines.append(
            "\t{ "
            + f"name = {lua_string(r['name'])}, meshId = {lua_string(r['meshId'])}, "
            + f"textureId = {lua_string(r['textureId'])}, color = {nums(r['color'])}, "
            + f"material = {lua_string(r['material'])}, transparency = {num(r['transparency'])}, "
            + f"size = {nums(r['size'])}, cframe = {nums(r['cframe'])}"
            + (f", surface = {lua_string(r['surface'])}" if surfaces else "")
            + " },"
        )
    lines += ["})", ""]
    return "\n".join(lines)


def main():
    dump = json.loads(DUMP.read_text(encoding="utf-8"))
    manifest = json.loads(MANIFEST.read_text(encoding="utf-8"))
    written = set()
    for key, value in manifest.items():
        if key.startswith("_"):
            continue
        rel = glb.entry(value)[0]
        pet = rel.startswith(PET_GLBS)
        out = OUT_PETS if pet else OUT_OTHERS
        out.mkdir(parents=True, exist_ok=True)
        prims = primitives(ROOT / rel)
        in_mesh = bool(glb.load(ROOT / rel)[0].get("extras", {}).get(SET_APART))
        names = {q["node"] for q in prims}
        # Two models can share every part name (the Frost Golem's are all the
        # Glacier Golem's too): of the imports that share as many, an Open
        # Cloud upload under this model's own key wins.
        scene = max(
            dump,
            key=lambda s: (len(names & {p["name"] for p in dump[s]["parts"]}), s == f"OC#{key}"),
        )
        parts = dump[scene]["parts"]
        if not names & {p["name"] for p in parts} or len(parts) > len(prims):
            print(f"skipped {key}: no import of {rel} ({len(prims)} meshes) in the dump")
            continue
        fits = {mode: match(parts, prims, mode) for mode in ("baked", "rigged")}
        mode = min(fits, key=lambda m: fits[m][2])
        pairs, offset, worst = fits[mode]
        if worst > MATCH_TOLERANCE:
            print(f"skipped {key}: its import is {worst:.3f} studs from the GLB ({scene})")
            continue
        rows, shapes = [], []
        for a, b in sorted(pairs.items(), key=lambda ab: prims[ab[1]]["node"]):
            part, prim = parts[a], prims[b]
            colour, material, transparency, surface, glow = prim["look"]
            if pet and glow >= PET_NEON_GLOW:
                material = "Neon"
            size = part["size"]
            if mode == "baked":
                cframe = part["cframe"]
            else:
                centre, spin = prim["rest"]
                cframe = list(centre + offset) + list(spin.reshape(-1))
                if not pet and min(size) <= CLAMPED:
                    # clamped to Roblox's smallest size: the GLB's own
                    true = prim["rigged"][1]
                    size = [float(t) if s <= CLAMPED else s for s, t in zip(size, true)]
            rows.append(
                {
                    "name": prim["node"],
                    "meshId": part["meshId"],
                    "textureId": part.get("textureId") or "",
                    "color": colour,
                    "material": material,
                    "transparency": max(transparency, part["transparency"]),
                    "size": size,
                    "cframe": cframe,
                    "surface": surface,
                }
            )
            shapes.append(prim["tris"] + offset)
        layers = ""
        if not key.startswith(LAYER_SKIP) and len(rows) > 1:
            every = np.concatenate([s.reshape(-1, 3) for s in shapes])
            height = float(every[:, 1].max() - every[:, 1].min())
            rows = [dict(r, size=list(r["size"]), cframe=list(r["cframe"])) for r in rows]
            drawn = drawn_scale(pet, height)
            close = []
            if "--layers" in sys.argv:
                trial = [dict(r) for r in rows]
                separate_layers(trial, shapes, height, close, None, drawn)  # a trial: nothing is written
                print(f"{key}: {len(close)} close layers" + "".join(
                    f"\n    {u} under {o}: {apart:.4f} apart over {shared:.4f}, {wide:.4f} across" for u, o, apart, shared, wide in sorted(close, key=lambda c: -c[3])[:6]
                ))
                continue
            if in_mesh:
                # tools/merge_joints.py ran this pass on the pieces, into the
                # mesh: a second pass would start from its plates, which are
                # thicker than the design's, and read their edges as layers
                _, left = separate_layers([dict(r) for r in rows], shapes, height, close, None, drawn)
                layers = f", layers: set apart in the mesh, {len(close)} still close" if close else ", layers: set apart in the mesh"
            else:
                moved, left = separate_layers(rows, shapes, height, close, None, drawn)
                layers = f", layers: {len(close)} close, {moved} faces set apart, {left} left" if close else ""
        missing = sorted({q["node"] for q in prims} - {r["name"] for r in rows})
        if missing:
            # a GLB re-exported with pieces the import predates: the pet
            # builds without them until the owner imports it again
            print(f"{key}: the import has no {', '.join(missing)}; re-import {rel} for them")
        path = out / f"{key}.luau"
        path.write_text(render(key, scene, mode, rows, not pet), encoding="utf-8", newline="\n")
        written.add(path)
        print(f"{key}: {len(rows)} parts from {scene}, {mode}, matched within {worst:.5f}{layers}")
    # Only on request: a module this run did not write may come from another
    # tool (the Tripo pets) or from an import no longer in the place
    # (ServerStorage.Imports was moved out on 2026-11-27, assets/imports/).
    stale = [old for old in [*OUT_PETS.glob("*.luau"), *OUT_OTHERS.glob("*.luau")] if old not in written]
    for old in stale:
        if "--prune" in sys.argv:
            old.unlink()
            print(f"removed {old.name}")
    if stale and "--prune" not in sys.argv:
        print(f"{len(stale)} module(s) not written this run, kept. Run with --prune to delete them.")


if __name__ == "__main__":
    main()
