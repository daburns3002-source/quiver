"""Frostpeak Pass's outer arena (area 6, docs/FROSTPEAK-PASS.md): the scenery
past each room's walls, built block by block after its sheet
(assets/concepts/blocky/arenas/area06_frostpeak_pass.jpg) the way
outer34_build.py builds areas 3 and 4, in the same frame and with the same
rules (room frame, 1 unit = 1 stud, nothing in the hole or over 1.5 studs in
a gate lane, sRGB vertex colours, one node per part, glowing parts white and
named by prefix).

    python -I outer6_build.py            # frostpeak_pass_outer_arena_roblox.glb
    python -I outer6_build.py --preview out.png

The room is the floor of a mountain pass: its ice lane runs on out of both
gates, a ridge of snow-capped ice blocks like the room's own walls backs
each side wall, snow lies deep and white beyond with drifts and snow-capped
grey rocks, clusters of glowing ice crystals stand in it, and grey mountains
with white tops close the pass in on either hand.
"""

import importlib.util
import pathlib
import sys

HERE = pathlib.Path(__file__).resolve().parent
spec = importlib.util.spec_from_file_location("outer34", HERE / "outer34_build.py")
o34 = importlib.util.module_from_spec(spec)
spec.loader.exec_module(o34)

Scene, jit, blocked, TOP, HOLE, GATE = o34.Scene, o34.jit, o34.blocked, o34.TOP, o34.HOLE, o34.GATE

# from the sheet and its kit
SNOW = [(244, 245, 252), (238, 239, 250), (248, 249, 253)]
SNOW_SHADE = (230, 227, 247)
ICE = [(56, 166, 242), (72, 176, 245), (44, 150, 232)]
ICE_PALE = (142, 210, 251)
ICE_DEEP = (28, 120, 207)
STONE = [(130, 133, 142), (112, 115, 126), (146, 149, 158)]
STONE_DARK = (94, 97, 107)
WOOD = (108, 62, 35)
WOOD_DARK = (68, 37, 24)


def lane(x, z):
    """The room's ice lane carried on out of each gate."""
    if abs(x) < 4.5 and abs(z) > HOLE[1]:
        return ICE[0] if (int(x // 3) + int(z // 3)) % 3 else ICE_PALE
    if abs(x) < 7.5 and abs(z) > HOLE[1]:
        return SNOW_SHADE
    return None


def ice_block(o, rng, cx, cz, w, h, d):
    """One of the wall's ice blocks: deep at its foot, a pale face stripe,
    a cap of snow a little wider than it is."""
    o.cube(cx, TOP, cz, w, h * 0.35, d, ICE_DEEP if rng.random() < 0.5 else ICE[2])
    o.cube(cx, TOP + h * 0.35, cz, w, h * 0.65, d, jit(rng, ICE[rng.randrange(3)], 5))
    o.cube(cx, TOP + h * 0.45, cz, w * 0.55, h * 0.3, d + 0.12, ICE_PALE)
    o.cube(cx, TOP + h, cz, w + 0.3, 0.55, d + 0.3, SNOW[rng.randrange(3)])
    if rng.random() < 0.5:
        o.cube(cx + rng.uniform(-w / 4, w / 4), TOP + h + 0.55, cz, w * 0.5, 0.35, d * 0.6, SNOW[2])


def ridge(s, side):
    """Ice blocks shoulder to shoulder behind a side wall, taller and more
    broken than the wall itself, in runs of a few blocks to a part."""
    rng = s.rng
    z = -HOLE[1] - 2
    while z < HOLE[1] + 2:
        o = s.new("Ridge", "Ridges")
        for _ in range(4):
            if z >= HOLE[1] + 2:
                break
            w = rng.uniform(2.6, 3.6)
            for row, depth in ((0, 3.0), (1, 3.4)):
                x = side * (HOLE[0] + 3.2 + row * 3.1 + rng.uniform(-0.2, 0.2))
                h = rng.uniform(4.0, 6.5) + row * rng.uniform(1.5, 4.0)
                ice_block(o, rng, x, z + w / 2, depth, h, w - 0.1)
            z += w


def snow_rock(s, o, cx, cz, size=1.0):
    """A grey rock under a cap of snow, as the room's cover is."""
    rng = s.rng
    w, d, h = 3.2 * size, 2.8 * size, 2.4 * size
    o.cube(cx, TOP, cz, w, h * 0.55, d, jit(rng, STONE[rng.randrange(3)], 6))
    o.cube(cx + 0.2 * size, TOP + h * 0.55, cz, w * 0.7, h * 0.45, d * 0.72, STONE[1])
    o.cube(cx - w * 0.42, TOP, cz + d * 0.3, w * 0.35, h * 0.3, d * 0.4, STONE_DARK)
    o.cube(cx + 0.2 * size, TOP + h, cz, w * 0.78, 0.5 * size, d * 0.8, SNOW[rng.randrange(3)])
    o.cube(cx, TOP + h * 0.55, cz + d * 0.3, w * 0.9, 0.3 * size, d * 0.35, SNOW_SHADE)


def drift(o, rng, cx, cz, w, d):
    """Snow blown into a low stepped bank."""
    o.cube(cx, TOP, cz, w, 0.6, d, SNOW_SHADE)
    o.cube(cx + rng.uniform(-0.4, 0.4), TOP + 0.6, cz, w * 0.7, 0.55, d * 0.7, SNOW[rng.randrange(3)])
    if rng.random() < 0.6:
        o.cube(cx + rng.uniform(-0.4, 0.4), TOP + 1.15, cz, w * 0.4, 0.45, d * 0.42, SNOW[2])


def crystals(s, cx, cz, big=1.0):
    """A cluster of ice crystals: the glow white for the game to tint, on a
    blue foot."""
    rng = s.rng
    foot = s.new("CrystalFoot", "Crystals")
    foot.cube(cx, TOP, cz, 2.4 * big, 0.5, 2.0 * big, ICE[2])
    foot.cube(cx, TOP + 0.5, cz, 1.6 * big, 0.3, 1.3 * big, ICE_PALE)
    o = s.new("Crystal", "Crystals", glow=True)
    for dx, dz, h, w in ((0, 0, 3.4, 0.9), (-0.8, 0.3, 2.2, 0.7), (0.75, -0.25, 2.6, 0.7), (0.2, 0.7, 1.5, 0.55)):
        o.cube(cx + dx * big, TOP + 0.8, cz + dz * big, w * big, h * big * rng.uniform(0.85, 1.1), w * big, (255, 255, 255))


def mountain(s, cx, cz, w, d, h):
    """A grey mountainside in steps, white from two thirds up."""
    rng = s.rng
    o = s.new("Peak", "Peaks")
    steps = 6
    y = TOP
    for k in range(steps):
        f = 1 - k * 0.15
        hh = h / steps
        x = cx + rng.uniform(-0.6, 0.6) * k
        z = cz + rng.uniform(-0.6, 0.6) * k
        snowy = k >= steps - 2
        col = SNOW[rng.randrange(3)] if snowy else jit(rng, STONE[rng.randrange(3)], 6)
        o.cube(x, y, z, w * f, hh, d * f, col)
        if not snowy and k >= 1:
            # snow lying on the step's shoulder
            o.cube(x + w * f * 0.2, y + hh, z + d * f * 0.28, w * f * 0.5, 0.4, d * f * 0.36, SNOW_SHADE)
        if not snowy and rng.random() < 0.7:
            o.cube(x - w * f * 0.5, y, z + rng.uniform(-d, d) * 0.25, w * 0.16, hh * 0.8, d * 0.3, STONE_DARK)
        y += hh


def lantern(s, cx, cz):
    """A wooden post with a lantern, lighting the lane out of a gate."""
    post = s.new("Post", "Posts")
    post.cube(cx, TOP, cz, 0.5, 3.4, 0.5, WOOD)
    post.cube(cx, TOP + 3.4, cz, 1.3, 0.3, 0.5, WOOD_DARK)
    post.cube(cx, TOP + 3.7, cz, 0.9, 0.3, 0.7, SNOW[0])
    glow = s.new("Lantern", "Posts", glow=True)
    glow.cube(cx + 0.45, TOP + 2.6, cz, 0.5, 0.7, 0.5, (255, 255, 255))


def frostpeak():
    s = Scene(6)
    rng = s.rng
    s.ground(SNOW, [SNOW_SHADE], patch=lane)
    ridge(s, -1)
    ridge(s, 1)
    # the pass's two sides: big mountains far out, lower shoulders nearer
    for x, z, w, d, h in [
        (-62, -40, 26, 24, 30), (-66, -6, 22, 26, 34), (-60, 30, 26, 24, 26), (-44, -52, 20, 14, 20),
        (62, -42, 26, 22, 32), (66, -8, 22, 26, 30), (60, 28, 26, 24, 28), (44, -52, 20, 14, 22),
        (-46, 12, 12, 14, 13), (46, 4, 12, 14, 14), (-42, -24, 10, 12, 11), (44, -26, 12, 12, 12),
        (-40, 46, 14, 12, 10), (40, 48, 14, 12, 11), (-22, -52, 12, 10, 14), (22, -53, 12, 10, 13),
    ]:
        mountain(s, x, z, w, d, h)
    # snow-capped rocks and drifts in the snow between
    rocks = s.new("Rocks", "Rocks")
    for _ in range(26):
        x, z = rng.uniform(-72, 72), rng.uniform(-57, 55)
        if not blocked(x, z, 5) and abs(abs(x) - (HOLE[0] + 5)) > 5 and abs(x) > 9:
            snow_rock(s, rocks, x, z, rng.uniform(0.7, 1.5))
    drifts = s.new("Drifts", "Drifts")
    for _ in range(34):
        x, z = rng.uniform(-72, 72), rng.uniform(-57, 55)
        if not blocked(x, z, 4) and abs(abs(x) - (HOLE[0] + 5)) > 5 and abs(x) > 9:
            drift(drifts, rng, x, z, rng.uniform(3, 7), rng.uniform(2.5, 5))
    # crystals: by the lanes, and out in the snow
    for x, z, big in [(-10, -41, 1.0), (10, -43, 1.2), (-10, 41, 1.1), (10, 43, 1.0), (-36, -8, 1.5), (36, 14, 1.4),
                      (-34, 34, 1.2), (35, -38, 1.3), (-54, 50, 1.6), (54, 46, 1.5), (0, -54, 1.4)]:
        if not blocked(x, z, 2):
            crystals(s, x, z, big)
    for x, z in [(-8, -36.5), (8, -36.5), (-8, 36.5), (8, 36.5)]:
        lantern(s, x, z)
    return s


if __name__ == "__main__":
    scene = frostpeak()
    scene.check()
    if "--preview" in sys.argv:
        o34.preview(scene, sys.argv[sys.argv.index("--preview") + 1], {"Crystal": (150, 225, 255), "Lantern": (255, 197, 82)})
    else:
        scene.glb(HERE / "frostpeak_pass_outer_arena_roblox.glb")
        print("wrote frostpeak_pass_outer_arena_roblox.glb")
