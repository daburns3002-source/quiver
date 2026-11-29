"""Frostpeak Pass's (area 6) room layouts, after its approved sheet
`assets/concepts/blocky/arenas/area06_frostpeak_pass.jpg` and
docs/FROSTPEAK-PASS.md ("Levels 6-1..6-10"). Imported by
`tools/area_levels.py`, which writes the rooms; checked there with
`tools/area34_rooms.py`'s rules (`fits`, `walkable`).

Pieces are (x, z, w, h, d) in studs from the room's centre, the room 35 x 58
with the start at (0, 23) and the exit at (0, -26.5). Ice is not a piece: it
is floor, a list of (x, z, w, d) rectangles a player slides on
(`Balance.RoomConfig.ice`, `Shared/Util/IceFloor`), drawn with the kit's ice
tile where every other tile is snow.

- **Frozen Lake** (`FrostLake`): the sheet's room. An ice lane down the
  middle, snow banks each side, no cover (the owner's open-floor rule).
- **Snowbound Pass** (`FrostPass`): mostly snow, with snowdrifts (low cover)
  and snow-capped rocks, and two small ice patches.
- **Icicle Gorge** (`FrostGorge`): a narrow room between close ice walls,
  ice down its whole floor.
- **Rimeheart's lake** (`FrostBoss`): the frozen lake, open, for his roll.
"""

ROCK = (3.6, 2.9, 3.6)
#: low cover: arrows fly over a snowdrift, nobody walks through it
DRIFT = (5.0, 1.2, 2.8)
#: the gorge's walls: a strip of ice blocks down each side
GORGE_WALL = (7.0, 4.5, 34.0)

#: the lake's ice lane, and the boss's (a little shorter, clear of both doors)
LAKE_ICE = [(0.0, -1.0, 17.0, 44.0)]
BOSS_ICE = [(0.0, -2.0, 19.0, 40.0)]
PASS_ICE = [(-7.5, 7.0, 9.0, 9.0), (7.5, -10.0, 9.0, 9.0)]
GORGE_ICE = [(0.0, -2.0, 20.0, 46.0)]


def rock(x, z):
    return (x, z, *ROCK)


def drift(x, z):
    return (x, z, *DRIFT)


PASS_ROCKS = [rock(sx * 9.5, 14.0) for sx in (-1, 1)] + [rock(sx * 9.5, -17.0) for sx in (-1, 1)]
PASS_DRIFTS = [drift(7.5, 4.0), drift(-7.5, -6.0)]
GORGE = [(sx * 14.0, -2.0, *GORGE_WALL) for sx in (-1, 1)]

#: (arena, pieces, ice): the area's layouts, in the order a level cycles them
LAYOUTS = [
    ("FrostLake", [], LAKE_ICE),
    ("FrostPass", PASS_ROCKS + PASS_DRIFTS, PASS_ICE),
    ("FrostGorge", GORGE, GORGE_ICE),
    ("FrostPass", PASS_ROCKS[:2] + PASS_DRIFTS, PASS_ICE),
    ("FrostLake", [], LAKE_ICE),
    ("FrostPass", PASS_DRIFTS + PASS_ROCKS[2:], PASS_ICE),
]
#: an Angel room is all snow: nothing to slide on while a card is chosen
ANGEL = ("FrostPass", [], [])
HEART = ("FrostBoss", [], BOSS_ICE)


def ice_lua(ice):
    """A room's `ice` field, or nothing for a room with none."""
    if not ice:
        return ""
    rows = [
        f"\t\t\t{{ offset = Vector2.new({x:g}, {z:g}), size = Vector2.new({w:g}, {d:g}) }},"
        for x, z, w, d in ice
    ]
    return "\t\tice = {\n" + "\n".join(rows) + "\n\t\t},\n"
