"""The Windswept Cliffs' outer arena (area 5, docs/WINDSWEPT-CLIFFS.md): the
scenery past each room's walls, built block by block after its sheet
(assets/concepts/blocky/arenas/area05_windswept_cliffs.jpg) the way
outer34_build.py builds areas 3 and 4, in the same frame and with the same
rules (room frame, 1 unit = 1 stud, nothing in the hole or over 1.5 studs in
a gate lane, sRGB vertex colours, one node per part, glowing parts white and
named by prefix).

    python -I outer5_build.py            # windswept_cliffs_outer_arena_roblox.glb
    python -I outer5_build.py --preview out.png

The room is a slate plateau with nothing round it but sky: its own cliff
falls away under the walls into a sea of cloud far below, grey-blue slate
spires stand up out of the cloud with short bright grass on their tops,
prayer flags (red, yellow, green, blue) are strung on posts along the near
spires, pale-blue wind streaks blow past, and a plank bridge leaves each
gate for the next plateau.

Second pass (owner, 2026-12-04: "i need the windswept cliffs outer arena to
be better"; picked "the sheet, then moving"): the cloud is the sheet's
billowing banks, built as voxels in the game's blocky look (the owner
turned down round puffs: "that looks ai"), white on top with the creases'
blue-grey down the sides of each step, piled up against the cliff and round
the spires' feet, where the first pass had flat tiles the game's outside
floor hid; the spires are the sheet's
clusters of stacked slate columns, each with its grass cap and grass
hanging over the edge, more of them and taller further out.
"""

import importlib.util
import math
import pathlib
import sys

import numpy as np
import trimesh

HERE = pathlib.Path(__file__).resolve().parent
spec = importlib.util.spec_from_file_location("outer34", HERE / "outer34_build.py")
o34 = importlib.util.module_from_spec(spec)
spec.loader.exec_module(o34)

Scene, jit, blocked, TOP, HOLE, GATE = o34.Scene, o34.jit, o34.blocked, o34.TOP, o34.HOLE, o34.GATE

# from the sheet
SLATE = [(112, 128, 160), (96, 110, 142), (128, 144, 176), (84, 96, 126)]
SLATE_TOP = (146, 162, 194)
GRASS = [(110, 190, 60), (132, 206, 72), (92, 168, 52)]
GRASS_DARK = (74, 146, 46)
# The cloud's lit tops, its body and the blue-grey of its creases.
CLOUD_TOP = (248, 250, 254)
CLOUD_BODY = (228, 236, 248)
CLOUD_CREASE = (168, 184, 214)
WOOD = (150, 98, 56)
WOOD_DARK = (112, 72, 40)
ROPE = (196, 168, 120)
FLAGS = [(222, 58, 52), (246, 200, 48), (82, 168, 70), (58, 110, 210)]
# The cloud's base. The game lays its outside floor (`ArenaModels`
# `outsideDepth`) just under it, in the creases' colour.
CLOUD_Y = -16.0
# The cloud is voxels, the game's own blocky look (owner, 2026-12-04: the
# round puffs "looks ai", picked blocky voxel clouds): cells this wide,
# heights in steps this tall.
CELL = 2.0
STEP = 1.0
# Cells per cloud part, so a part stays well under Roblox's 20,000
# triangles a mesh.
CELLS_PER_PART = 1600
# How far the cloud runs: past the usual extent (x +-76.5, z +-61), since
# the camera sees further at the cloud's depth than at the floor's.
FIELD = (84.0, 74.0)
# Where a side with nothing next to it reaches down to: under the game's
# outside floor, so no gap shows at a bank's foot.
CLOUD_FOOT = CLOUD_Y - 1.5

# A top's colour by how far it stands over the lowest cell round it.
TOP_SHADES = [(204, 216, 238), (216, 226, 245), (230, 236, 250), (242, 246, 253), (250, 252, 255)]

FACE_SIDES = {(1, 0): ((1, 0, 0), [(1, 0, 0), (1, 1, 0), (1, 1, 1), (1, 0, 1)]),
              (-1, 0): ((-1, 0, 0), [(0, 0, 1), (0, 1, 1), (0, 1, 0), (0, 0, 0)]),
              (0, 1): ((0, 0, 1), [(0, 0, 1), (1, 0, 1), (1, 1, 1), (0, 1, 1)]),
              (0, -1): ((0, 0, -1), [(1, 0, 0), (0, 0, 0), (0, 1, 0), (1, 1, 0)])}


def lerp(a, b, t):
    return tuple(int(round(a[i] + (b[i] - a[i]) * t)) for i in range(3))


class CloudObj(o34.Obj):
    """A part of the voxel cloud: a run of cells of one height map, drawn
    as their tops and only the sides that show (a lower neighbour), white
    on top, a white band down each step's side and the creases' blue-grey
    below it, as the sheet shades its cloud."""

    def __init__(self, name, group, field):
        super().__init__(name, group)
        self.field = field
        self.cells = []

    def bounds(self):
        """Each cell's box, for the hole check."""
        f = self.field
        return [(f.x(i) - CELL / 2, CLOUD_FOOT, f.z(j) - CELL / 2, f.x(i) + CELL / 2, f.top(i, j), f.z(j) + CELL / 2) for i, j in self.cells]

    def mesh(self):
        f = self.field
        v, n, c, tris = [], [], [], []

        def quad(corners, normal, col):
            base = len(v)
            for p in corners:
                v.append(p)
                n.append(normal)
                c.append([*col, 255])
            tris.extend([[base, base + 1, base + 2], [base, base + 2, base + 3]])

        for i, j in self.cells:
            lvl = f.level[i][j]
            top = f.top(i, j)
            x0, x1 = f.x(i) - CELL / 2, f.x(i) + CELL / 2
            z0, z1 = f.z(j) - CELL / 2, f.z(j) + CELL / 2
            white = f.shade[i][j]
            quad([(x0, top, z0), (x0, top, z1), (x1, top, z1), (x1, top, z0)], (0, 1, 0), white)
            for (di, dj), (normal, corners) in FACE_SIDES.items():
                nl = f.at(i + di, j + dj)
                if nl >= lvl:
                    continue
                low = CLOUD_Y + nl * STEP if nl > 0 else CLOUD_FOOT
                band = max(low, top - STEP)
                for y0, y1, col in ((band, top, lerp(white, CLOUD_BODY, 0.35)), (low, band, lerp(CLOUD_CREASE, CLOUD_BODY, 0.25))):
                    if y1 - y0 < 0.01:
                        continue
                    lo, hi = (x0, y0, z0), (x1, y1, z1)
                    quad([tuple(hi[k] if q[k] else lo[k] for k in range(3)) for q in corners], normal, col)
        return trimesh.Trimesh(
            vertices=np.array(v, float),
            faces=np.array(tris, int),
            vertex_normals=np.array(n, float),
            vertex_colors=np.array(c, np.uint8),
            process=False,
        )


class CloudField:
    """The cloud's height map: a level (0 = none) for every cell, from the
    highest dome over it."""

    def __init__(self):
        self.ni = int(2 * FIELD[0] / CELL)
        self.nj = int(2 * FIELD[1] / CELL)
        self.level = [[0] * self.nj for _ in range(self.ni)]
        self.shade = [[CLOUD_TOP] * self.nj for _ in range(self.ni)]

    def x(self, i):
        return -FIELD[0] + CELL * (i + 0.5)

    def z(self, j):
        return -FIELD[1] + CELL * (j + 0.5)

    def top(self, i, j):
        return CLOUD_Y + self.level[i][j] * STEP

    def at(self, i, j):
        if 0 <= i < self.ni and 0 <= j < self.nj:
            return self.level[i][j]
        return 0

    def in_hole(self, i, j):
        x, z = self.x(i), self.z(j)
        return abs(x) - CELL / 2 < HOLE[0] and abs(z) - CELL / 2 < HOLE[1]

    def dome(self, cx, cy, cz, rx, ry, rz):
        """A rounded heap: its top `ry` over `cy` at its middle, falling
        away to its rim."""
        i0, i1 = int((cx - rx + FIELD[0]) / CELL), int((cx + rx + FIELD[0]) / CELL) + 1
        j0, j1 = int((cz - rz + FIELD[1]) / CELL), int((cz + rz + FIELD[1]) / CELL) + 1
        for i in range(max(0, i0), min(self.ni, i1 + 1)):
            for j in range(max(0, j0), min(self.nj, j1 + 1)):
                d = ((self.x(i) - cx) / rx) ** 2 + ((self.z(j) - cz) / rz) ** 2
                if d >= 1 or self.in_hole(i, j):
                    continue
                h = cy + ry * math.sqrt(1 - d)
                lvl = int((h - CLOUD_Y) / STEP)
                if lvl > self.level[i][j]:
                    self.level[i][j] = lvl


def edge_distance(x, z):
    """How far a point lies outside the hole's rectangle (0 inside)."""
    dx = max(0.0, abs(x) - HOLE[0])
    dz = max(0.0, abs(z) - HOLE[1])
    return math.hypot(dx, dz)


def cloud_sea(s, feet):
    """The billowing cloud far under the plateau, as voxels: rounded heaps
    over the whole field, piled higher against the cliff and round each
    spire's foot (`feet`), with smaller heaps on top; split into parts by
    quarter. Nothing reaches into the hole's own shaft (it is the
    cliff's)."""
    rng = s.rng
    field = CloudField()

    def lift_at(x, z):
        near = edge_distance(x, z)
        lift = max(0.0, 1 - near / 12) * 6.5
        for fx, fz, fr in feet:
            d = math.hypot(x - fx, z - fz)
            if d < fr + 7:
                lift = max(lift, (1 - max(0.0, d - fr) / 7) * 4.5)
        return lift

    def add(x, z, r, lift):
        rx, rz = r * rng.uniform(0.9, 1.15), r * rng.uniform(0.9, 1.15)
        ry = r * rng.uniform(0.75, 0.95)
        y = CLOUD_Y - 2.0 + rng.uniform(0, 1.2) + lift
        field.dome(x, y, z, rx, ry, rz)
        # a smaller heap or two on top, the sheet's billows
        for _ in range(rng.choice((0, 1, 1))):
            r2 = r * rng.uniform(0.45, 0.65)
            x2, z2 = x + rng.uniform(-0.45, 0.45) * r, z + rng.uniform(-0.45, 0.45) * r
            field.dome(x2, y + ry * rng.uniform(0.5, 0.75), z2, r2, r2 * rng.uniform(0.7, 0.9), r2)

    step = 9.6
    gx = -FIELD[0] + 2
    while gx < FIELD[0] - 1:
        gz = -FIELD[1] + 2
        while gz < FIELD[1] - 1:
            x, z = gx + rng.uniform(-2.8, 2.8), gz + rng.uniform(-2.8, 2.8)
            add(x, z, rng.uniform(4.2, 7.0), lift_at(x, z))
            gz += step
        gx += step
    # banks pressed against the cliff, all the way round
    a = -HOLE[0] - 4
    while a < HOLE[0] + 4:
        for sign in (-1, 1):
            r = rng.uniform(3.6, 5.0)
            add(a, sign * (HOLE[1] + r * 0.6 + rng.uniform(0, 1.2)), r, rng.uniform(5.0, 7.5))
        a += rng.uniform(3.5, 5)
    a = -HOLE[1] - 4
    while a < HOLE[1] + 4:
        for sign in (-1, 1):
            r = rng.uniform(3.6, 5.0)
            add(sign * (HOLE[0] + r * 0.6 + rng.uniform(0, 1.2)), a, r, rng.uniform(5.0, 7.5))
        a += rng.uniform(3.5, 5)

    # each heap's rim blue-grey, its middle white: tops shade by how high
    # they stand over the lowest cell round them, so every billow reads as
    # one from straight above, as the sheet shades them
    for i in range(field.ni):
        for j in range(field.nj):
            lvl = field.level[i][j]
            if lvl <= 0:
                continue
            ring = min(field.at(i + di, j + dj) for di in (-2, -1, 0, 1, 2) for dj in (-2, -1, 0, 1, 2))
            rise = lvl - ring
            col = TOP_SHADES[min(rise, len(TOP_SHADES) - 1)]
            field.shade[i][j] = jit(rng, col, 2)

    parts = {}
    for i in range(field.ni):
        for j in range(field.nj):
            if field.level[i][j] <= 0:
                continue
            key = ("N" if field.z(j) < 0 else "S") + ("W" if field.x(i) < 0 else "E")
            o = parts.get(key)
            if not o or len(o.cells) >= CELLS_PER_PART:
                prefix = f"Cloud{key}"
                s.counts[prefix] = s.counts.get(prefix, 0) + 1
                o = parts[key] = CloudObj(f"{prefix}_{s.counts[prefix]:03d}", "Clouds", field)
                s.objs.append(o)
            o.cells.append((i, j))


def cliff_skirt(s):
    """The plateau's own cliff under the walls: slate blocks stepping down
    from the floor to the cloud, ragged, with grass on the lip."""
    rng = s.rng
    rx, rz = HOLE

    def block(x, z, w, d):
        if blocked(x, z) and abs(x) < GATE + 1:
            return
        o = s.new("Cliff", "Cliff")
        y = TOP
        depth = rng.uniform(11, 16)
        steps = 3
        for k in range(steps):
            f = 1 - k * 0.18
            hh = depth / steps
            o.cube(x, y - hh, z, w * f, hh, d * f, jit(rng, SLATE[rng.randrange(4)], 6))
            y -= hh
        if rng.random() < 0.7:
            o.cube(x, TOP - 0.3, z, w * 0.9, 0.3, d * 0.9, GRASS[rng.randrange(3)])
            # grass hanging over the lip, outward
            if rng.random() < 0.6:
                ox = 0 if abs(z) > rz else (1 if x > 0 else -1)
                oz = 0 if ox else (1 if z > 0 else -1)
                o.cube(x + ox * w * 0.5, TOP - 1.4, z + oz * d * 0.5, 0.7 if ox == 0 else 0.25, 1.1, 0.7 if oz == 0 else 0.25, GRASS_DARK)

    a = -rx - 2
    while a < rx + 2:
        w = rng.uniform(3, 5)
        if not abs(a + w / 2) < GATE + 1.5:
            block(a + w / 2, -rz - 1.6, w, 3.2)
            block(a + w / 2, rz + 1.6, w, 3.2)
        a += w
    a = -rz - 2
    while a < rz + 2:
        d = rng.uniform(3, 5)
        block(-rx - 1.6, a + d / 2, 3.2, d)
        block(rx + 1.6, a + d / 2, 3.2, d)
        a += d


def column(o, rng, cx, cz, w, bottom, top):
    """A slate column stacked from blocks about three studs tall, each a
    shade of its own and a little off true, as the sheet draws its seams;
    its grass cap and the grass hanging over its edges on top."""
    y = bottom
    while y < top - 0.5:
        h = min(rng.uniform(2.4, 3.6), top - y)
        bw = w * rng.uniform(0.96, 1.04)
        o.cube(cx + rng.uniform(-0.18, 0.18), y, cz + rng.uniform(-0.18, 0.18), bw, h, bw, jit(rng, SLATE[rng.randrange(4)], 7))
        y += h
    o.cube(cx, top - 0.05, cz, w * 1.04, 0.55, w * 1.04, GRASS[rng.randrange(3)])
    # grass over the edges
    for side in rng.sample(((1, 0), (-1, 0), (0, 1), (0, -1)), rng.randint(2, 3)):
        along = rng.uniform(-w * 0.25, w * 0.25)
        dw = rng.uniform(0.25, 0.4) * w
        dh = rng.uniform(0.8, 1.8)
        px = cx + side[0] * (w * 0.52) + (along if side[0] == 0 else 0)
        pz = cz + side[1] * (w * 0.52) + (along if side[1] == 0 else 0)
        o.cube(px, top - dh, pz, dw if side[0] == 0 else 0.3, dh, dw if side[1] == 0 else 0.3, GRASS_DARK)
    for _ in range(rng.randint(0, 2)):
        o.cube(cx + rng.uniform(-w / 3, w / 3), top + 0.5, cz + rng.uniform(-w / 3, w / 3), 0.6, 0.45, 0.6, GRASS[rng.randrange(3)])
    return top + 0.5


def spire(s, cx, cz, h, w=4.0, flags=False):
    """A cluster of slate columns out of the cloud, the sheet's spires: a
    main column `h` over the floor and one to three lower ones leaning on
    it, every top grassed."""
    rng = s.rng
    o = s.new("Spire", "Spires")
    bottom = CLOUD_Y - 1
    top = TOP + h
    cap = column(o, rng, cx, cz, w, bottom, top)
    for _ in range(rng.randint(1, 3)):
        ang = rng.uniform(0, 2 * math.pi)
        sw = w * rng.uniform(0.45, 0.7)
        dist = (w + sw) * 0.42
        sx, sz = cx + math.cos(ang) * dist, cz + math.sin(ang) * dist
        if blocked(sx, sz, sw / 2 + 1):
            continue
        column(o, rng, sx, sz, sw, bottom, top - rng.uniform(1.5, max(2.0, min(8.0, h + 6))))
    # a ledge block or two stepping off the main column's side
    for _ in range(rng.randint(0, 2)):
        side = rng.choice((-1, 1))
        ly = rng.uniform(CLOUD_Y + 5, top - 3)
        if ly < top - 3:
            o.cube(cx + side * (w * 0.6), ly, cz + rng.uniform(-1, 1), w * 0.35, rng.uniform(1.5, 3), w * 0.5, SLATE[rng.randrange(4)])
    if flags:
        post_with_flags(s, cx - w * 0.36, cz, cap, cx + w * 0.36, cz)
    return cap


def post_with_flags(s, x0, z0, y, x1, z1):
    """Two wooden posts and a string of prayer flags between them."""
    o = s.new("Flags", "Flags")
    for x, z in ((x0, z0), (x1, z1)):
        o.cube(x, y, z, 0.3, 2.4, 0.3, WOOD)
    n = max(3, int(math.hypot(x1 - x0, z1 - z0) / 0.7))
    for k in range(n):
        t = (k + 0.5) / n
        x = x0 + (x1 - x0) * t
        z = z0 + (z1 - z0) * t
        sag = 0.5 * math.sin(math.pi * t)
        o.cube(x, y + 2.2 - sag, z, 0.08, 0.06, 0.08, ROPE)
        o.cube(x, y + 1.7 - sag, z, 0.5, 0.5, 0.08, FLAGS[k % 4])


def bridge(s, sign):
    """Planks out of a gate (north sign -1, south +1) to the next plateau, at
    the floor, with rope rails on low posts (under 1.5 studs in the lane)."""
    o = s.new("Bridge", "Bridges")
    z = sign * (HOLE[1] + 0.2)
    end = sign * 52
    k = 0
    while (end - z) * sign > 0:
        o.box(-2.2, TOP - 0.35, z, 2.2, TOP - 0.05, z + sign * 0.9, WOOD if k % 2 else WOOD_DARK)
        z += sign * 1.0
        k += 1
    for x in (-2.5, 2.5):
        zz = sign * (HOLE[1] + 1)
        while (end - zz) * sign > 0:
            o.cube(x, TOP - 0.3, zz, 0.3, 1.3, 0.3, WOOD_DARK)
            zz += sign * 4
        o.box(x - 0.06, TOP + 0.85, sign * (HOLE[1] + 1), x + 0.06, TOP + 0.95, end, ROPE)
    # the next plateau's lip, beyond the lane, standing on its own columns
    p = s.new("Plateau", "Cliff")
    z0 = sign * 52
    rng = s.rng
    x = -14.0
    while x < 14:
        w = rng.uniform(2.6, 4.0)
        depth = rng.uniform(12, 17)
        p.box(x, TOP - depth, z0, min(14, x + w), TOP, z0 + sign * 9, jit(rng, SLATE[rng.randrange(4)], 7))
        x += w
    p.box(-13.5, TOP, z0 + sign * 0.5, 13.5, TOP + 0.3, z0 + sign * 8.5, GRASS[0])
    for x in (-10, -5, 5, 10):
        p.cube(x, TOP + 0.3, z0 + sign * 2, 2.4, 1.8, 2.4, SLATE[2])
    for x in (-13, 13):
        p.cube(x, TOP - 1.2, z0 + sign * 0.1, 0.9, 1.2, 0.3, GRASS_DARK)


def wind(s, cx, y, cz, length, along_x=True):
    """A glowing streak of wind, in steps."""
    o = s.new("Wind", "Wind", glow=True)
    for k in range(4):
        off = k * length / 4
        w = length / 4 + 0.4
        if along_x:
            o.box(cx + off, y + 0.25 * math.sin(k), cz, cx + off + w, y + 0.25 * math.sin(k) + 0.18, cz + 0.35, (255, 255, 255))
        else:
            o.box(cx, y + 0.25 * math.sin(k), cz + off, cx + 0.35, y + 0.25 * math.sin(k) + 0.18, cz + off + w, (255, 255, 255))


def floating_rock(s, x, y, z, w):
    """A small island in the air: a grass top on slate tapering to a point."""
    rng = s.rng
    o = s.new("Float", "Spires")
    d = w * rng.uniform(0.8, 1.0)
    o.cube(x, y, z, w, 1.3, d, SLATE[rng.randrange(4)])
    o.cube(x, y - 1.0, z, w * 0.65, 1.0, d * 0.65, SLATE[3])
    o.cube(x, y - 1.7, z, w * 0.32, 0.7, d * 0.32, SLATE[1])
    o.cube(x, y + 1.3, z, w * 1.02, 0.35, d * 1.02, GRASS[rng.randrange(3)])
    o.cube(x + w * 0.52, y + 0.5, z, 0.25, 0.8, d * 0.3, GRASS_DARK)


def spire_sites(rng):
    """Where the spires stand: spaced out over the whole sky round the
    plateau, clear of the hole, both bridges and the next plateaus; low
    near the walls, taller further out, as the sheet has them."""
    sites = []
    tries = 0
    while len(sites) < 28 and tries < 6000:
        tries += 1
        x, z = rng.uniform(-74, 74), rng.uniform(-66, 66)
        near = edge_distance(x, z)
        if near < 7:
            continue
        if abs(x) < 18 and abs(z) > HOLE[1] - 1:
            continue  # the bridge and the next plateau
        gap = 14 if near < 20 else 17
        if any(math.hypot(x - a, z - b) < gap for a, b, *_ in sites):
            continue
        if near < 15:
            h, w = rng.uniform(2.5, 9), rng.uniform(4.2, 5.6)
        elif near < 32:
            h, w = rng.uniform(6, 15), rng.uniform(4.5, 6.5)
        else:
            h, w = rng.uniform(8, 19), rng.uniform(5, 7)
        sites.append((x, z, h, w))
    return sites


def windswept():
    s = Scene(5)
    rng = s.rng
    sites = spire_sites(rng)
    # a few low stubs too, their tops just out of the cloud
    stubs = []
    for _ in range(40):
        x, z = rng.uniform(-72, 72), rng.uniform(-57, 57)
        if edge_distance(x, z) < 6 or (abs(x) < 18 and abs(z) > HOLE[1] - 1):
            continue
        if any(math.hypot(x - a, z - b) < 11 for a, b, *_ in sites + stubs):
            continue
        stubs.append((x, z, rng.uniform(-9, -4), rng.uniform(2.5, 3.8)))
        if len(stubs) >= 9:
            break
    feet = [(x, z, w * 0.9) for x, z, _, w in sites + stubs]
    cloud_sea(s, feet)
    cliff_skirt(s)
    bridge(s, -1)
    bridge(s, 1)
    # prayer flags on the nearer spires that stand high enough to show them
    flagged = sorted((edge_distance(x, z), i) for i, (x, z, h, _) in enumerate(sites) if h > 4)[:7]
    flag_ids = {i for _, i in flagged}
    for i, (x, z, h, w) in enumerate(sites):
        spire(s, x, z, h, w, flags=i in flag_ids)
    for x, z, h, w in stubs:
        spire(s, x, z, h, w)
    # floating rocks
    placed = 0
    for _ in range(80):
        x, z = rng.uniform(-70, 70), rng.uniform(-56, 56)
        if edge_distance(x, z) < 6 or (abs(x) < 18 and abs(z) > HOLE[1] - 1):
            continue
        if any(math.hypot(x - a, z - b) < w * 0.5 + 4 for a, b, _, w in sites):
            continue
        floating_rock(s, x, rng.uniform(-5, 5), z, rng.uniform(2.6, 4.4))
        placed += 1
        if placed >= 10:
            break
    # wind streaks blowing across, outside the room
    for x, y, z, l, ax in [(-60, 3, -30, 14, True), (30, 5, -45, 16, True), (-70, 2, 20, 12, True), (40, 4, 40, 14, True),
                           (-40, 6, -56, 12, True), (58, -2, 10, 12, False), (-58, 1, -10, 12, False)]:
        if not blocked(x, z, 2):
            wind(s, x, y, z, l, ax)
    return s


def check(s):
    """The builder's own check, with the cloud puffs' boxes as well."""
    s.check()
    bad = []
    for o in s.objs:
        for x0, _, z0, x1, _, z1 in getattr(o, "bounds", lambda: [])():
            if x1 > -HOLE[0] and x0 < HOLE[0] and z1 > -HOLE[1] and z0 < HOLE[1]:
                bad.append(o.name)
                break
    tris = {o.name: len(o.mesh().faces) for o in s.objs}
    worst = max(tris, key=tris.get)
    print(f"{sum(tris.values())} triangles in all; biggest part {worst} {tris[worst]}")
    if bad:
        raise SystemExit(f"cloud in the hole: {bad}")
    if tris[worst] > 19000:
        raise SystemExit(f"{worst} has {tris[worst]} triangles")


def preview(s, out, tints):
    """Painter's-algorithm render of every triangle from outer34's steep
    three-quarter view from the south, lit by its normal, for holding
    against the sheet."""
    from PIL import Image, ImageDraw

    W, H = 1672, 941
    pitch = math.radians(58)
    scale = 10.8
    light = np.array([0.35, 0.85, 0.4])
    light /= np.linalg.norm(light)
    view = np.array([0, math.cos(pitch), math.sin(pitch)])
    polys = []
    for o in s.objs:
        m = o.mesh()
        v = np.asarray(m.vertices)
        cols = np.asarray(m.visual.vertex_colors)[:, :3].astype(float)
        nrm = np.asarray(m.vertex_normals)
        tint = tints.get(o.name.split("_")[0]) if o.glow else None
        for tri in np.asarray(m.faces):
            p = v[tri]
            fn = np.cross(p[1] - p[0], p[2] - p[0])
            if np.dot(fn, view) <= 0:
                continue
            nn = nrm[tri].mean(0)
            shade = 1.0 if tint else 0.55 + 0.45 * max(0.0, float(np.dot(nn, light)))
            base = np.array(tint, float) if tint else cols[tri].mean(0)
            pts = [(W / 2 + q[0] * scale, H / 2 + (q[2] * math.sin(pitch) - q[1] * math.cos(pitch)) * scale) for q in p]
            depth = float(np.mean(p[:, 2] * math.cos(pitch) + p[:, 1] * math.sin(pitch)))
            polys.append((depth, pts, tuple(int(min(255, c * shade)) for c in base)))
    polys.sort(key=lambda q: q[0])
    img = Image.new("RGB", (W, H), CLOUD_CREASE)
    d = ImageDraw.Draw(img)
    rx, rz = HOLE
    for _, pts, col in polys:
        d.polygon(pts, fill=col)
    # the room on top, flat, so the outside reads against it
    d.polygon([(W / 2 + x * rx * scale, H / 2 + (z * rz * math.sin(pitch) - TOP * math.cos(pitch)) * scale) for x, z in ((-1, -1), (1, -1), (1, 1), (-1, 1))], fill=(120, 132, 160))
    img.save(out)


if __name__ == "__main__":
    scene = windswept()
    check(scene)
    if "--preview" in sys.argv:
        preview(scene, sys.argv[sys.argv.index("--preview") + 1], {"Wind": (200, 236, 255)})
    else:
        scene.glb(HERE / "windswept_cliffs_outer_arena_roblox.glb")
        print("wrote windswept_cliffs_outer_arena_roblox.glb")
