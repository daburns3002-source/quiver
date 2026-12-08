"""Lean a GLB's whole model back about X, under one new root node.

    python -I tools/glb_tilt.py <in.glb> <out.glb> <degrees>

The game's camera looks down at 68 degrees, so a model drawn upright and
flat (the Gloomwing: a moth pinned wings-out, a stud deep) reads edge-on,
as a line. Leaning it back shows its face to the camera. It has to be done
in the GLB, before tools/merge_joints.py and the upload: the game fits a
model's clips to its imported parts by one of four turns about Y
(`Util/ModelClip.fit`), so a lean added in the game alone would be undone
by the first clip. Under a root node, the parts' rest places and every
clip lean together.

`degrees` leans the top away from the front (glTF's +Z).
"""
import json
import math
import struct
import sys


def main():
    src, out, degrees = sys.argv[1], sys.argv[2], float(sys.argv[3])
    data = open(src, "rb").read()
    magic, version, _ = struct.unpack_from("<4sII", data, 0)
    assert magic == b"glTF" and version == 2, "not a GLB"
    length, kind = struct.unpack_from("<I4s", data, 12)
    assert kind == b"JSON"
    gltf = json.loads(data[20 : 20 + length])
    rest = data[20 + length :]

    scene = gltf["scenes"][gltf.get("scene", 0)]
    roots = scene["nodes"]
    assert not any(n.get("name") == "tilt" for n in gltf["nodes"]), "already leaned"
    half = math.radians(-degrees) / 2
    gltf["nodes"].append(
        {"name": "tilt", "rotation": [math.sin(half), 0, 0, math.cos(half)], "children": roots}
    )
    scene["nodes"] = [len(gltf["nodes"]) - 1]

    body = json.dumps(gltf, separators=(",", ":")).encode()
    body += b" " * (-len(body) % 4)
    total = 12 + 8 + len(body) + len(rest)
    with open(out, "wb") as f:
        f.write(struct.pack("<4sII", b"glTF", 2, total))
        f.write(struct.pack("<I4s", len(body), b"JSON"))
        f.write(body)
        f.write(rest)
    print(f"{out}: leaned {degrees} degrees back under a new root ({len(roots)} old roots)")


main()
