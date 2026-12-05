"""An outer arena's `*_outer_ids.json` from an Open Cloud upload of its
GLB, with no File > Import 3D: the mesh ids and sizes come from Studio
(`InsertService:LoadAsset`, one printed line a part,
`name|meshId|sx,sy,sz|px,py,pz`), each part's place from the builder
itself, turned half round as the importer turns it.

    uv run --with trimesh --with numpy python -I outer_ids_from_dump.py \
        outer6_build.py frostpeak <dump.txt> frostpeak_pass_outer_ids.json

`frostpeak` is the function in the builder that returns the scene. The
dump's positions (relative to the import's pivot) are only used to check
the two agree.
"""
import importlib.util
import json
import pathlib
import re
import statistics
import sys

HERE = pathlib.Path(__file__).resolve().parent
builder, func, dump, out = sys.argv[1:5]
spec = importlib.util.spec_from_file_location("builder", HERE / builder)
module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(module)
scene = getattr(module, func)()

centres = {}
for o in scene.objs:
    # the drawn mesh's own bounds: boxes, and the Cliffs' round cloud puffs
    lo, hi = (list(map(float, v)) for v in o.mesh().bounds)
    centres[o.name] = ([(lo[i] + hi[i]) / 2 for i in range(3)], [hi[i] - lo[i] for i in range(3)])

rows, shifts = [], [[], [], []]
for line in pathlib.Path(dump).read_text(encoding="utf-8").splitlines():
    if not line.strip():
        continue
    name, mesh, size, place = line.split("|")
    size = [float(v) for v in size.split(",")]
    place = [float(v) for v in place.split(",")]
    centre, span = centres[name]
    turned = [-centre[0], centre[1], -centre[2]]
    for i in range(3):
        shifts[i].append(place[i] - turned[i])
        assert abs(size[i] - span[i]) < 0.02, (name, size, span)
    rows.append(
        {
            "name": name,
            "group": re.sub(r"_\d+$", "", name),
            "meshId": mesh,
            "size": [round(v, 5) for v in size],
            "offset": [round(v, 5) for v in turned],
        }
    )
missing = sorted(set(centres) - {r["name"] for r in rows})
assert not missing, missing
shift = [statistics.median(s) for s in shifts]
worst = max(abs(v - shift[i]) for i in range(3) for v in shifts[i])
print(f"{len(rows)} parts; pivot sits {[round(v, 3) for v in shift]} from the GLB's origin; worst disagreement {worst:.4f}")
assert worst < 0.05, worst
rows.sort(key=lambda r: r["name"])
(HERE / out).write_text(json.dumps(rows, indent=1) + "\n", encoding="utf-8", newline="\n")
print("wrote", out)
