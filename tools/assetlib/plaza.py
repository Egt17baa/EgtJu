"""The plaza: the garden of the station, where people lived. Their houses are around it, under a vault of screens that
makes a sky: at sunset or in the morning, so it is lit twice (HAS_DAY).

The floor is at y = 0 and north is -Z. Everything is made by code: see village.py, plants.py and houses.py. The screens
of the vault are not here, but in src/levels/plaza.gd: their light is in emitters()."""
import numpy as np

from . import houses, play
from .bake import Emitters
from .gltf import scaling, translation, turn
from .hangar import Ground
from .houses import DARK, EDGE, FRAME, LINE
from .outlines import faces, lathe, loft, prism, slab, tube
from .pieces import FLOOR, THING, add_glowing, panel, placed, room_boxes, sheet, sphere, tinted, window_light
from .plants import Leaves, cypress, ring_planter, tree
from .village import LEAVES, MATERIALS, PAVING_METRES, STUCCO_METRES, TIMBER_METRES, TURF_METRES

HAS_DAY = True
#: It is in many small pieces between the grass and the rings of tiles: none is left out because nobody was seen to see it.
KEEPS_FLOOR = True
FLOOR_HALF = 34.0
PANORAMA_EYE = (0.0, 2.2, 0.0)
METRES = STUCCO_METRES
#: Half of the plaza from front to front, and how far one can walk. src/levels/plaza.gd has the same.
FRONT_X, FRONT_Z, WALK_X, WALK_Z = 26.4, 31.3, 24.5, 29.4
SLOT = 12.5
#: The top of the vault. Its screens are a little over the ribs.
VAULT = 15.5
#: Where its screens reach the ground. src/levels/plaza.gd has the same.
FOOT = (33.6, 40.0)
BEHIND = -0.03
#: Towards the light of each hour. src/levels/plaza.gd has the same.
SUNS = {False: np.array([-0.80, 0.50, 0.30]), True: np.array([0.60, 0.92, 0.38])}

LEMON = (-13.0, 13.0)
HIVE = (-18.6, 17.2)
TABLE = (13.0, -2.2)
TABLE_LONG = 12.6
#: The beds of flowers: x, z, turn, and what grows in them.
FLOWERS = ((17.4, -20.0, 0, ("lavender", "daisy")), (3.6, -17.6, 20, ("poppy", "daisy")), (-10.4, -16.2, -15, ("marigold", "daisy")),
           (-18.5, -1.5, 90, ("bell", "lavender")), (1.0, 5.0, -25, ("marigold", "poppy")), (15.6, 10.4, 90, ("bell", "daisy")))
FLOWER_BOX = (3.4, 0.46, 1.4)
#: The trees that give shade: x, z and the side of their box.
SHADE = ((-6.5, -7.0, 2.6), (8.4, 14.5, 2.6))
#: The benches in the open: x, z and turn.
BENCHES = ((-8.0, 13.2, 95), (6.2, -20.5, 200), (-3.5, 17.5, 100), (19.8, 8.6, 270))
FOUNTAIN = (0.0, -1.0)
#: The lamps of the garden, one beside each bed and some more: x and z. The camera goes over them.
LAMPS = ((20.4, -20.6), (6.2, -16.4), (-13.0, -17.2), (-18.5, 0.8), (3.3, 6.0), (18.5, 19.8), (-9.0, 16.4), (5.6, 12.4), (-9.6, -8.6), (10.6, 5.4), (10.6, -9.8))
#: The loudspeaker of the start, on its post.
SPEAKER = (4.6, 18.6)
#: The other ones, on the walls: x, z and turn.
SPEAKERS = ((-FRONT_X + 0.2, -6.25, 90), (FRONT_X - 0.2, 6.25, 270), (-5.4, FRONT_Z - 0.3, 180))
#: House 41: the middle of its front.
HOME = (15.0, -FRONT_Z)


def _at(x, z, degrees):
    return translation(x, 0, z) @ turn(degrees)


def _houses():
    west, east, north, south = 90, 270, 0, 180
    blue, green, rose, yellow, teal = (("cloth_blue", "cloth_white"), ("cloth_green", "cloth_white"), ("cloth_rose", "cloth_white"),
                                       ("cloth_yellow", "cloth_white"), ("cloth_teal", "cloth_white"))
    rows = (
        # x, z, turn, and what houses.house() takes: roof, width, height, depth, colors, seed, number.
        (-FRONT_X, -2 * SLOT, west, ("flat", 11.2, 6.3, 3.6, "stucco_butter", "door_green", green, 4, "03"), dict(floors=2, ivy=1)),
        (-FRONT_X, 0.0, west, ("glaze", 10.8, 5.7, 3.6, "stucco_white", "door_blue", blue, 6, "12"), dict(floors=2, door_at=1.4, ivy=-1)),
        (-FRONT_X, SLOT, west, ("barrel", 9.6, 3.4, 3.6, "stucco_coral", "door_yellow", yellow, 5, "17"), dict()),
        (-FRONT_X, 2 * SLOT, west, ("flat", 11.0, 6.3, 3.6, "stucco_sky", "door_plum", rose, 9, "22"), dict(floors=2, door_at=-1.8, ivy=-1)),
        (FRONT_X, -2 * SLOT, east, ("clay", 10.8, 5.9, 3.6, "stucco_sage", "door_plum", rose, 11, "38"), dict(floors=2, door_at=-1.5)),
        (FRONT_X, -SLOT, east, ("flat", 11.0, 6.4, 3.6, "stucco_coral", "door_blue", teal, 7, "35"), dict(floors=2, ivy=-1, door_at=1.6)),
        (FRONT_X, 0.0, east, ("door_blue", 11.0, 5.8, 3.6, "stucco_butter", "door_yellow", blue, 12, "31"), dict(floors=2, shop=True, door_at=-1.2)),
        (FRONT_X, 2 * SLOT, east, ("barrel", 10.0, 3.5, 3.6, "stucco_lilac", "door_green", green, 15, "26"), dict(ivy=1)),
        (-15.0, -FRONT_Z, north, ("barrel", 10.4, 3.5, 3.6, "stucco_sky", "door_yellow", yellow, 21, "44"), dict(ivy=-1)),
        (-15.0, FRONT_Z, south, ("clay", 10.8, 5.8, 3.6, "stucco_lilac", "door_blue", blue, 18, "01"), dict(floors=2, door_at=1.5)),
        (15.0, FRONT_Z, south, ("flat", 11.0, 6.3, 3.6, "stucco_sage", "door_yellow", yellow, 14, "24"), dict(floors=2, ivy=1, shop=True)),
    )
    parts = []
    for x, z, degrees, values, more in rows:
        parts += placed(houses.house(*values, **more), _at(x, z, degrees))
    # House 41: like the others, but nobody has cared for it. Its door opens, and there is a room behind.
    home = houses.house("flat", 10.8, 3.9, 0.4, "stucco_white", "door_plum", teal, 28, "41", plants=False, leaf=THING + "door_41", tag=THING + "number_41", lamp_tag=THING + "light_41")
    return parts + placed(home, _at(*HOME, 0)) + placed(_room(), _at(*HOME, 0))


def _box(material, x, y, z, w, h, d, metres=METRES, bevel=0.0):
    """Around x and z, from y upwards."""
    return slab(material, (x - w / 2, y, z - d / 2), (x + w / 2, y + h, z + d / 2), metres, bevel)


def _room():
    """Behind the door of house 41, that is at the origin and looks at +Z: from x -2.6 to 2.4, and from z -4.6 to -0.4."""
    x0, x1, z0, z1, high = -2.6, 2.4, -4.6, -0.4, 2.85
    half, parts = houses.DOOR_WIDE / 2, []
    parts.append(sheet("planks", (x0, 0.02, z1), (x1 - x0, 0, 0), (0, 0, z0 - z1), TIMBER_METRES))
    parts.append(sheet("stucco_white", (x0, high, z0), (x1 - x0, 0, 0), (0, 0, z1 - z0), METRES))
    parts.append(sheet("stucco_white", (x0, 0, z1), (0, 0, z0 - z1), (0, high, 0), METRES))
    parts.append(sheet("stucco_white", (x1, 0, z0), (0, 0, z1 - z0), (0, high, 0), METRES))
    # The wall of the door, seen from inside.
    front = houses.wall("stucco_white", -x1, -x0, 0, high, [(-half, 0, half, houses.DOOR_HIGH)])
    parts += placed([front], translation(0, 0, z1) @ turn(180))
    # The one at the back, with its small window open.
    hole = (0.35, 1.25, 1.35, 2.15)
    parts.append(houses.wall("stucco_sky", x0, x1, 0, high, [hole], z0))
    parts += houses.window(*hole, z=z0, lit=houses.WARM)
    # Two shutters, folded against the wall.
    for side, x in ((-1, hole[0] - 0.27), (1, hole[2] + 0.27)):
        parts += placed(slab("cloth_teal", (0, hole[1] - 0.03, 0), (0.5, hole[3] + 0.03, 0.04), METRES), translation(x - 0.25, 0, z0 + 0.02))
    # The bed, still in its plastic.
    bx, bz = -1.55, -3.35
    parts += _box("planks", bx, 0.02, bz, 1.5, 0.32, 2.3, TIMBER_METRES)
    parts += _box("planks", bx, 0.02, -4.52, 1.5, 1.05, 0.08, TIMBER_METRES)
    parts += _box("cloth_white", bx, 0.34, bz, 1.42, 0.24, 2.2, METRES, 0.05)
    parts += _box("china", bx, 0.56, bz + 0.28, 1.5, 0.05, 1.62, METRES, 0.02)
    for i in range(7):
        # The folds of the plastic.
        z = bz - 0.45 + i * 0.24
        parts += placed(_box("china", 0, 0.60, 0, 1.3, 0.015, 0.03), translation(bx, 0, z) @ turn((-1) ** i * 9))
    parts += _box("cloth_blue", bx, 0.58, -4.15, 1.0, 0.15, 0.48, METRES, 0.05)
    # Beside the pillow, the socket, with its small light.
    sx = bx + 0.98
    parts += _box("metal_white", sx, 0.86, z0 + 0.03, 0.24, 0.24, 0.05, METRES)
    parts += _box("metal_dark", sx - 0.045, 0.95, z0 + 0.06, 0.03, 0.07, 0.02) + _box("metal_dark", sx + 0.045, 0.95, z0 + 0.06, 0.03, 0.07, 0.02)
    parts += _box("teal_line", sx, 0.89, z0 + 0.06, 0.10, 0.016, 0.012)
    # A table with a cup that nobody has used, and the device with the message.
    parts += _box("planks", 1.55, 0.72, -3.7, 1.3, 0.06, 0.75, TIMBER_METRES)
    for x in (1.0, 2.1):
        for z in (-4.0, -3.4):
            parts += _box("metal_dark", x, 0.02, z, 0.05, 0.7, 0.05)
    parts += placed([lathe("china", [(0.0, 0.0), (0.045, 0.0), (0.055, 0.11), (0.048, 0.11), (0.04, 0.02), (0.0, 0.02)], 12, METRES)],
                    translation(1.95, 0.78, -3.6) @ _standing())
    parts += placed(_box("metal_dark", 0, 0, 0, 0.42, 0.30, 0.03) + _box("teal_line", 0, 0.03, 0.017, 0.36, 0.24, 0.004), translation(1.35, 0.79, -3.75) @ turn(-14))
    parts += _box("metal_dark", 1.35, 0.78, -3.77, 0.2, 0.02, 0.14)
    parts += placed(houses.bench(0.9), translation(1.5, 0, -2.6) @ turn(180))
    parts += _box("cloth_teal", 0.1, 0.02, -2.4, 1.9, 0.02, 1.3) + _box("cloth_white", 0.1, 0.025, -2.4, 1.6, 0.02, 1.0) + _box("cloth_teal", 0.1, 0.03, -2.4, 1.45, 0.02, 0.85)
    # What the neighbours have brought: drawings of the children over the bed, and a shelf with pots.
    for i, (color, mark) in enumerate((("cloth_yellow", "cloth_blue"), ("chalk", "cloth_rose"), ("chalk", "cloth_teal"), ("cloth_yellow", "cloth_rose"))):
        at = translation(x0 + 0.012, 1.32 + (i % 2) * 0.12, -4.0 + i * 0.42) @ turn(90) @ _roll((-1) ** i * 5)
        parts += placed([houses.quad(color, -0.15, 0, 0.15, 0.22, 0.0), houses.quad(mark, -0.10, 0.04, 0.02, 0.15, 0.004), houses.quad("metal_dark", 0.05, 0.05, 0.09, 0.18, 0.004)], at)
    parts += _box("planks", 1.9, 2.1, z0 + 0.12, 0.8, 0.04, 0.22, TIMBER_METRES)
    for x, color in ((1.68, "clay"), (2.08, "china")):
        parts += placed([lathe(color, [(0.0, 0.0), (0.055, 0.0), (0.08, 0.14), (0.065, 0.14), (0.0, 0.11)], 12, METRES)], translation(x, 2.14, z0 + 0.13) @ _standing())
    return parts + _box("window_soft", 0.0, high - 0.05, -2.5, 0.9, 0.05, 0.9)


def _roll(degrees):
    c, s = np.cos(np.radians(degrees)), np.sin(np.radians(degrees))
    return np.array([[c, -s, 0, 0], [s, c, 0, 0], [0, 0, 1, 0], [0, 0, 0, 1]], float)


def _standing():
    """What lathe() makes, with its axis upwards."""
    m = np.eye(4)
    m[:3, :3] = [[1, 0, 0], [0, 0, 1], [0, -1, 0]]
    return m


def _bulkhead(wide, high, hole, _sides=0):
    """A wall of the station with an opening: hole gives its outline, from its lower right corner upwards, to the lower left one. The
    wall is laid in squares around the box of the opening, and a ring of narrow faces goes from one to the other."""
    hole = np.asarray(hole, float)
    half, top = np.abs(hole[:, 0]).max() + 0.25, hole[:, 1].max() + 0.25
    parts = [houses.wall("stucco_white", -wide / 2, wide / 2, 0, high, [(-half, 0, half, top)])]
    center = np.array([0.0, top * 0.5])

    def border(p):
        way = p - center
        return center + way * min(half / max(abs(way[0]), 1e-9), (top * 0.5) / max(abs(way[1]), 1e-9))

    quads = []
    for a, b in zip(hole, hole[1:]):
        c, d = border(b), border(a)
        ring = [a, d, c, b]
        if abs(abs(d[0]) - half) < 1e-6 and abs(c[1] - top) < 1e-6 or abs(abs(c[0]) - half) < 1e-6 and abs(d[1] - top) < 1e-6:
            ring = [a, d, (np.sign(d[0] + c[0]) * half, top), c, b]
        quads.append([(x, y, 0.0) for x, y in ring])
    parts.append(faces("stucco_white", quads, METRES))
    # It is of the station: two pillars at its ends, two beside the opening and a plinth between them.
    for side in (-1, 1):
        for x in (wide / 2 - 0.35, half + 0.55):
            parts += _box(FRAME, side * x, 0, 0.0, 0.42, high - 0.3, 0.36, METRES, 0.07) + _box(DARK, side * x, 0, 0.0, 0.5, 0.34, 0.46, METRES, 0.05)
        x0, x1 = sorted((side * (half + 0.76), side * (wide / 2 - 0.56)))
        parts += slab(EDGE, (x0, 0, 0), (x1, 0.5, 0.08), METRES) + slab("planks", (x0, high - 1.5, 0), (x1, high - 1.2, 0.06), TIMBER_METRES)
    return parts


def _ring_of(outline, steps):
    """A frame around an opening. outline: function of how far out, that gives its points. steps: (out, z, material)."""
    parts = []
    for (r0, z0, material), (r1, z1, _) in zip(steps, steps[1:]):
        a, b = outline(r0), outline(r1)
        quads = [[(*a[i], z0), (*a[i + 1], z0), (*b[i + 1], z1), (*b[i], z1)] for i in range(len(a) - 1)]
        parts.append(faces(material, quads, METRES))
    return parts


def _airlock():
    """The way out, at the north: a round hatch of the station among the houses. At the origin, and it looks at +Z."""
    radius, center, low = 2.0, 1.75, -np.arcsin(1.75 / 2.0)

    def circle(out):
        r = radius + out
        start = -np.arcsin(min(center / r, 1.0))
        a = np.linspace(start, np.pi - start, 41)
        return np.c_[np.cos(a) * r, center + np.sin(a) * r]

    parts = _bulkhead(12.4, 7.4, circle(0.55))
    parts += _ring_of(circle, [(0.55, 0.0, FRAME), (0.55, 0.34, FRAME), (0.46, 0.42, FRAME), (0.33, 0.42, DARK), (0.31, 0.36, "teal_line"), (0.25, 0.36, DARK),
                               (0.23, 0.42, FRAME), (0.04, 0.42, FRAME), (0.0, 0.34, DARK), (0.0, -0.7, DARK)])
    for i in range(12):
        # The bolts of the frame.
        a = np.radians(-20 + i * 20)
        x, y = np.cos(a) * (radius + 0.75), center + np.sin(a) * (radius + 0.75)
        parts += placed([lathe(DARK, [(0.09, 0.0), (0.09, 0.05), (0.0, 0.05)], 8, METRES)], translation(x, y, 0.0))
    # Its two leaves.
    arc = circle(0.02)
    for side in (1, -1):
        points = arc[:21] if side > 0 else arc[20:]
        front = [(x, y, -0.22) for x, y in points]
        closing = [(0.0, 0.0, -0.22)]
        parts.append(faces(FRAME, [closing + front], METRES))
        for y0, y1 in ((0.35, 1.5), (1.75, 2.9)):
            x0, x1 = sorted((side * 0.22, side * 1.35))
            parts += slab(DARK, (x0, y0, -0.22), (x1, y0 + 0.10, -0.18), METRES) + slab(DARK, (x0, y1 - 0.10, -0.22), (x1, y1, -0.18), METRES)
        x0, x1 = sorted((side * 0.03, side * 0.13))
        parts += slab("cloth_yellow", (x0, 0.0, -0.22), (x1, center + radius, -0.17), METRES)
        parts += slab("teal_line", (min(side * 0.35, side * 0.95), 1.56, -0.22), (max(side * 0.35, side * 0.95), 1.68, -0.185), METRES)
    # The chamber behind.
    x, y, z = 2.4, 3.9, -4.2
    parts.append(sheet("metal_white", (-x, 0.0, -0.4), (2 * x, 0, 0), (0, 0, z + 0.4), METRES))
    parts.append(sheet("metal_white", (-x, y, z), (2 * x, 0, 0), (0, 0, -0.4 - z), METRES))
    parts.append(sheet("metal_white", (-x, 0, -0.4), (0, 0, z + 0.4), (0, y, 0), METRES))
    parts.append(sheet("metal_white", (x, 0, z), (0, 0, -0.4 - z), (0, y, 0), METRES))
    parts.append(sheet("metal_white", (-x, 0, z), (2 * x, 0, 0), (0, y, 0), METRES))
    # And from outside: the camera looks over the garden wall beside it.
    wide, high, back = x + 0.1, y + 0.1, z - 0.1
    parts.append(sheet("metal_white", (-wide, 0, back), (0, 0, -0.4 - back), (0, high, 0), METRES))
    parts.append(sheet("metal_white", (wide, 0, -0.4), (0, 0, back + 0.4), (0, high, 0), METRES))
    parts.append(sheet("metal_white", (wide, 0, back), (-2 * wide, 0, 0), (0, high, 0), METRES))
    parts.append(sheet("metal_white", (-wide, high, -0.4), (2 * wide, 0, 0), (0, 0, back + 0.4), METRES))
    for t in (-1.2, -2.4, -3.6):
        for a, b in (((-x, 0), (-x + 0.18, y)), ((x - 0.18, 0), (x, y))):
            parts += slab(DARK, (a[0], a[1], t - 0.12), (b[0], b[1], t + 0.12), METRES)
        parts += slab("eave_line", (-1.4, y - 0.06, t - 0.1), (1.4, y - 0.02, t + 0.1), METRES)
    # The wall over it: a cornice, panels and pipes among the ivy.
    parts += placed(houses.cornice(12.4, 7.2, 0.35), translation(0, 0, 0))
    leaves = Leaves(31)
    for side in (-1, 1):
        for k, dx in enumerate((4.6, 4.95, 5.3)):
            parts.append(tube((DARK, "metal_brass", DARK)[k], [(side * dx, 0, 0.12), (side * dx, 5.6 - k * 0.5, 0.12), (side * (dx + 0.5), 6.2 - k * 0.5, 0.12),
                                                               (side * 6.2, 6.2 - k * 0.5, 0.12)], 0.07, 7))
        leaves.climber("ivy", (side * 6.1, 0.2, 0.05), (-side * 2.6, 0, 0), (0, 7.0, 0), np.array([0, 0, 1.0]), 70, 0.62, 0.25,
                       lambda u, v: u < 0.75 - 0.5 * np.abs(v - 0.25) + 0.12 * np.sin(v * 23))
        parts += houses.pots(leaves, [(side * 3.5, 0.8, 0.8, "round")], leaves.rng)
    parts.append(leaves.part())
    return parts


def _gate():
    """Where one comes in, at the south: a wide door of the station, closed, under an arch of flowers."""
    half, high = 2.4, 3.6

    def outline(out):
        w, h, c = half + out, high + out, 0.7
        return np.array([(w, 0), (w, h - c), (w - c, h), (0, h), (-w + c, h), (-w, h - c), (-w, 0)])

    parts = _bulkhead(12.4, 7.0, outline(0.45))
    parts += _ring_of(outline, [(0.45, 0.0, FRAME), (0.45, 0.3, FRAME), (0.3, 0.38, DARK), (0.28, 0.33, "eave_line"), (0.22, 0.33, DARK), (0.2, 0.38, FRAME),
                                (0.0, 0.38, DARK), (0.0, -0.3, DARK)])
    for side in (-1, 1):
        parts += houses.piece("gate", translation(0, 0, -0.3) @ scaling(side, 1.0, 1.0), "door_green")
    parts += houses.cornice(12.4, 6.8, 0.35)
    leaves = Leaves(33)
    leaves.climber("blossom", (-3.6, 0.2, 0.3), (7.2, 0, 0), (0, 5.4, 0), np.array([0, 0, 1.0]), 150, 0.66, 0.35,
                   lambda u, v: abs(u - 0.5) * 7.2 > half + 0.25 or v * 5.4 > high + 0.15 + 0.3 * np.sin(u * 17))
    parts += houses.pots(leaves, [(-3.4, 0.9, 0.8, "round"), (3.4, 0.9, 0.8, "round"), (-4.4, 0.8, 0.5, "lavender"), (4.4, 0.8, 0.5, "daisy")], leaves.rng)
    return parts + [leaves.part()]


def _goal():
    """The wall where they played: a goal painted on it, and the scores, in chalk. At the origin, and it looks at +Z."""
    parts = slab("stucco_sky", (-5.2, 0, -0.4), (5.2, 4.4, 0.0), METRES)
    parts += slab(FRAME, (-5.35, 4.4, -0.5), (5.35, 4.62, 0.12), METRES, 0.05)
    parts += slab("stucco_white", (-5.2, 0, 0.0), (5.2, 0.35, 0.06), METRES)
    paint = lambda x0, y0, x1, y1: houses.quad("chalk", x0, y0, x1, y1, 0.012)
    parts += [paint(-2.75, 0.35, -2.6, 2.75), paint(2.0, 0.35, 2.15, 2.75), paint(-2.6, 2.6, 2.0, 2.75)]
    net = []
    for i in range(1, 12):
        x = -2.6 + 4.6 * i / 12
        net.append([(x - 0.012, 0.35, 0.010), (x + 0.012, 0.35, 0.010), (x + 0.012, 2.6, 0.010), (x - 0.012, 2.6, 0.010)])
    for i in range(1, 6):
        y = 0.35 + 2.25 * i / 6
        net.append([(-2.6, y - 0.012, 0.010), (2.0, y - 0.012, 0.010), (2.0, y + 0.012, 0.010), (-2.6, y + 0.012, 0.010)])
    parts.append(faces("chalk", net, METRES))
    # Where the ball has hit.
    rng = np.random.default_rng(4)
    for _ in range(14):
        x, y, r = rng.uniform(-3.4, 2.8), rng.uniform(0.6, 3.4), 0.10
        a = np.arange(8) / 8 * 2 * np.pi
        parts.append(faces("stone_edge", [[(x + np.cos(t) * r, y + np.sin(t) * r, 0.014) for t in a]], METRES))
    # The board: the scores, and the marks they were counted with, five by five.
    tag = THING + "scoreboard"
    parts += slab("planks" + tag, (2.6, 0.95, 0.0), (4.9, 2.75, 0.05), TIMBER_METRES)
    parts.append(houses.quad("chalkboard" + tag, 2.7, 1.05, 4.8, 2.65, 0.055))
    z = 0.06
    strokes = [[(3.64, 1.99, z), (3.86, 1.99, z), (3.86, 2.04, z), (3.64, 2.04, z)], [(2.8, 1.60, z), (4.7, 1.61, z), (4.7, 1.625, z), (2.8, 1.615, z)]]
    for left, count in ((2.82, 22), (4.05, 3)):
        for i in range(count):
            group, k = i // 5, i % 5
            x, y = left + group % 3 * 0.29, 1.37 - group // 3 * 0.24
            if k < 4:
                x += k * 0.05
                strokes.append([(x, y, z), (x + 0.016, y, z), (x + 0.024, y + 0.17, z), (x + 0.008, y + 0.17, z)])
            else:
                strokes.append([(x - 0.02, y + 0.03, z + 0.001), (x + 0.2, y + 0.12, z + 0.001), (x + 0.2, y + 0.138, z + 0.001), (x - 0.02, y + 0.048, z + 0.001)])
    parts.append(faces("chalk" + tag, strokes, METRES))
    parts += [houses.digits("22", 3.17, 1.74, z, 0.30, "chalk" + tag), houses.digits("3", 4.33, 1.74, z, 0.30, "chalk" + tag)]
    ball = sphere((-3.6, 0.19, 0.5), 0.17, 8)
    parts.append(faces("cloth_white", ball, METRES))
    leaves = Leaves(41)
    leaves.climber("ivy", (-5.2, 0.4, 0.0), (10.4, 0, 0), (0, 4.4, 0), np.array([0, 0, 1.0]), 90, 0.6, 0.2,
                   lambda u, v: v > 0.84 - 0.10 * np.sin(u * 14) or u < 0.10)
    return parts + [leaves.part()] + placed(houses.bench(), translation(-4.0, 0, 0.7) @ turn(0))


def _greenhouse():
    """Glass and ribs, with its plants against the panes. At the origin, and it looks at +Z."""
    wide, high, deep = 10.4, 3.2, 1.6
    half, parts, leaves = wide / 2, [], Leaves(51)
    for x in np.linspace(-half, half, 9):
        parts += slab(FRAME, (x - 0.07, 0, -0.1), (x + 0.07, high, 0.08), METRES)
    for y in (0.7, 2.1, high):
        parts += slab(FRAME, (-half, y - 0.06, -0.08), (half, y + 0.06, 0.1), METRES)
    parts += slab("planks", (-half, 0, -0.08), (half, 0.66, 0.05), TIMBER_METRES)
    parts.append(houses.quad("window_soft", -half, 0.6, half, high, -deep))
    parts.append(faces("stucco_sage", [[(-half, 0.6, -0.1), (half, 0.6, -0.1), (half, 0.6, -deep), (-half, 0.6, -deep)]], METRES))
    for i in range(26):
        x = -half + 0.4 + (wide - 0.8) * (i + 0.5) / 26
        kind = ("fern", "broad", "grass", "lemon", "blossom", "fern", "herb")[i % 7]
        leaves.tuft(kind, (x, 0.62, -0.8 + 0.3 * (i % 2)), leaves.rng.uniform(1.3, 1.9), 0.15, turn=leaves.rng.uniform(-0.3, 0.3))
    parts += houses.barrel_roof(wide, high, 3.6, "metal_white", False)
    parts += houses.pots(leaves, [(-3.6, 0.7, 0.6, "round"), (-2.8, 0.6, 0.45, "bell"), (0.4, 0.65, 0.55, "marigold"), (3.2, 0.7, 0.62, "round"), (4.1, 0.6, 0.42, "poppy")], leaves.rng)
    return parts + [leaves.part()]


def _ribs():
    """The arches that hold the vault, thin and white, with a line of light."""
    parts, a = [], np.linspace(0, np.pi, 37)

    def arch(out):
        # Upright up to a height, and round from there.
        w, h, straight = FRONT_X + 0.9 - out, VAULT - out, 5.0
        c, s = np.cos(a), np.sin(a)
        curve = np.c_[np.sign(c) * np.abs(c) ** 0.72 * w, straight + np.abs(s) ** 0.9 * (h - straight)]
        return np.concatenate([[(w, 0.0)], curve, [(-w, 0.0)]])

    outer = np.array([p for i, p in enumerate(arch(0.0)) if i == 0 or np.hypot(*(p - arch(0.0)[i - 1])) > 1e-6])
    far = np.concatenate([[0.0], np.cumsum(np.hypot(*np.diff(outer, axis=0).T))])
    count = int(round(far[-1] / 2.0))
    stretch = far[-1] / count / 2.0

    def along(s):
        """A point of the arch, by its length, and which way is in."""
        at = lambda t: np.stack([np.interp(t, far, outer[:, 0]), np.interp(t, far, outer[:, 1])], 1)
        way = at(np.minimum(s + 0.5, far[-1])) - at(np.maximum(s - 0.5, 0.0))
        way /= np.linalg.norm(way, axis=1, keepdims=True)
        return at(s), np.c_[-way[:, 1], way[:, 0]]

    for z in (-1.5 * SLOT, -0.5 * SLOT, 0.5 * SLOT, 1.5 * SLOT):
        for k in range(count):
            # Each stretch is bent as the arch is there.
            for part in houses.piece("rib"):
                # Without its two ends, that touch the next ones, and its back, that touches the vault.
                corners = part.p[part.tris]
                hidden = (np.abs(corners[..., 0]) > 0.98).all(1) & (np.ptp(corners[..., 0], axis=1) < 0.01) | (corners[..., 1] < 0.012).all(1)
                part.tris = part.tris[~hidden]
                at, into = along((k + 0.5) * 2.0 * stretch + part.p[:, 0] * stretch)
                out = at + into * part.p[:, 1:2]
                ahead = np.c_[into[:, 1], -into[:, 0]]
                part.p = np.c_[out, z - part.p[:, 2]]
                part.n = np.c_[ahead * part.n[:, :1] + into * part.n[:, 1:2], -part.n[:, 2]]
                corners = part.p[part.tris]
                wrong = (np.cross(corners[:, 1] - corners[:, 0], corners[:, 2] - corners[:, 0]) * part.n[part.tris].sum(1)).sum(1) < 0
                part.tris = np.where(wrong[:, None], part.tris[:, ::-1], part.tris)
                parts.append(part)
        light = arch(0.69)
        parts.append(faces(LINE, [[(*light[i], z - 0.07), (*light[i], z + 0.07), (*light[i + 1], z + 0.07), (*light[i + 1], z - 0.07)] for i in range(len(light) - 1)], METRES))
        for side in (-1, 1):
            parts += houses.piece("foot", translation(side * (FRONT_X + 0.1), 0, z) @ turn(-90 * side))
    # Along the vault, from arch to arch.
    for t in (0.2, 0.36, 0.5, 0.64, 0.8):
        x, y = np.interp(t * np.pi, a, arch(0.12)[1:-1, 0]), np.interp(t * np.pi, a, arch(0.12)[1:-1, 1])
        parts += slab(FRAME, (x - 0.09, y - 0.09, -FRONT_Z - 6.0), (x + 0.09, y + 0.09, FRONT_Z + 6.0), METRES)
    return parts


def _strings():
    """Lamps that hang from side to side, high over everything."""
    parts = []
    for i, z in enumerate((-12.5, 0.0, 12.5, 24.0)):
        t = np.linspace(-1, 1, 23)
        x, y = t * (FRONT_X + 0.4), 7.5 + 1.3 * t ** 2
        points = np.c_[x, y, np.full(23, z) + np.sin(t * 3 + i) * 0.5]
        parts.append(tube(DARK, points, 0.024, 3))
        bulbs = np.concatenate([sphere(p - [0, 0.17, 0], 0.1, 3) for p in points[1:-1]])
        parts.append(faces("bulb", bulbs, METRES))
        parts.append(faces(DARK, [q for p in points[1:-1] for q in _cap(p)], METRES))
    return parts


def _cap(at):
    x, y, z = at
    r, low, top = 0.045, y - 0.1, y
    c = [(x - r, z - r), (x + r, z - r), (x + r, z + r), (x - r, z + r)]
    return [[(*c[(i + 1) % 4],), (*c[i],)] and [(c[i][0], low, c[i][1]), (c[i][0], top, c[i][1]), (c[(i + 1) % 4][0], top, c[(i + 1) % 4][1]),
                                                (c[(i + 1) % 4][0], low, c[(i + 1) % 4][1])] for i in range(4)]


def _speaker(tag):
    """A loudspeaker at the origin that looks at +Z, and the blanket over it."""
    parts = _box("metal_dark", 0, 0, 0, 0.56, 0.78, 0.4, METRES, 0.05)
    for y, r in ((0.24, 0.19), (0.57, 0.11)):
        parts += placed([lathe("metal_white", [(r, 0.0), (r * 0.9, 0.03), (r * 0.3, -0.04), (0.0, -0.03)], 14, METRES)], translation(0, y, 0.205))
    # A blanket with its folds: it falls longer at its corners.
    count, rings = 24, []
    angles = np.arange(count) / count * 2 * np.pi
    c, s = np.cos(angles), np.sin(angles)
    square = 1.0 / np.maximum(np.abs(c), np.abs(s))
    for y, grow, wave in ((0.84, 0.0, 0.0), (0.84, 0.9, 0.0), (0.77, 1.04, 0.0), (0.45, 1.12, 0.05), (0.12, 1.2, 0.09), (-0.16, 1.26, 0.13), (-0.16, 0.0, 0.0)):
        k = square ** 0.8 * grow * (1 + wave * np.cos(angles * 6 + 0.6))
        drop = (square - 1.0) * 0.45 * (y < 0.2) * (grow > 0.0)
        rings.append(np.c_[c * k * 0.31, y - drop, s * k * 0.24])
    return parts, loft(np.array(rings), [["cloth_rose" + tag] * 5 + ["metal_dark" + tag]] * count, METRES) + _stripes(rings, tag)


def _stripes(rings, tag):
    """The bands of the blanket, a hair over it."""
    result = []
    for k, material in ((0.35, "cloth_white"), (0.62, "cloth_teal")):
        a, b = np.array(rings[3]), np.array(rings[4])
        low, top = a + (b - a) * (k + 0.12), a + (b - a) * k
        out = np.array([1.015, 1.0, 1.015])
        count = len(a)
        result.append(faces(material + tag, [[top[(i + 1) % count] * out, low[(i + 1) % count] * out, low[i] * out, top[i] * out] for i in range(count)], METRES))
    return result


def _speakers():
    box, cloth = _speaker(THING + "blanket_0")
    x, z = SPEAKER
    parts = placed(box + cloth, translation(x, 1.55, z) @ turn(20))
    parts += _box(DARK, x, 0, z, 0.5, 0.12, 0.5, METRES, 0.04) + _box("planks", x, 0.1, z, 0.16, 1.46, 0.16, TIMBER_METRES)
    for i, (x, z, degrees) in enumerate(SPEAKERS):
        box, cloth = _speaker(THING + f"blanket_{i + 1}")
        parts += placed(box + cloth + _box(DARK, 0, 0.3, -0.35, 0.12, 0.12, 0.5), translation(x, 3.4, z) @ turn(degrees) @ translation(0, 0, 0.45))
    return parts


def _table():
    """Forty-one plates, and not a single chair."""
    x, z = TABLE
    half, parts = TABLE_LONG / 2, []
    for i in range(3):
        parts += slab("planks", (x - 0.6 + i * 0.405, 0.74, z - half), (x - 0.6 + i * 0.405 + 0.39, 0.80, z + half), TIMBER_METRES)
    parts += slab("cloth_white", (x - 0.26, 0.80, z - half - 0.01), (x + 0.26, 0.812, z + half + 0.01), METRES)
    for at in np.linspace(z - half + 0.7, z + half - 0.7, 5):
        for side in (-1, 1):
            parts.append(tube(DARK, [(x + side * 0.5, 0, at), (x + side * 0.2, 0.74, at)], 0.035, 6))
        parts += slab(DARK, (x - 0.35, 0.36, at - 0.03), (x + 0.35, 0.42, at + 0.03), METRES)
    tag = THING + "plates"
    plate = [lathe("china" + tag, [(0.0, 0.012), (0.075, 0.012), (0.13, 0.03), (0.09, 0.0)][::-1], 12, METRES)]
    spots = [(x + side * 0.40, z - half + 0.42 + i * (TABLE_LONG - 0.84) / 19) for side in (-1, 1) for i in range(20)] + [(x, z - half + 0.2)]
    for px, pz in spots:
        parts += placed(plate, translation(px, 0.81, pz) @ _standing())
        parts += _box("cloth_blue" + tag, px, 0.805, pz + 0.21, 0.13, 0.006, 0.09)
    leaves, rng = Leaves(61), np.random.default_rng(2)
    for i, at in enumerate(np.linspace(z - half + 1.2, z + half - 1.2, 6)):
        # Jugs with flowers, and candles.
        material = ("glaze", "clay", "china")[i % 3]
        parts += placed([lathe(material, [(0.0, 0.0), (0.06, 0.0), (0.085, 0.08), (0.05, 0.17), (0.06, 0.2), (0.0, 0.19)], 10, METRES)], translation(x + 0.02, 0.81, at) @ _standing())
        leaves.tuft(("daisy", "bell", "marigold", "poppy")[i % 4], (x + 0.02, 0.95, at), 0.4, 0.1)
        parts += _box("bulb", x + rng.uniform(-0.12, 0.12), 0.812, at + 0.9, 0.05, 0.12, 0.05)
    return parts + [leaves.part()]


def _earth(x, z, w, d, y):
    return faces("soil", [[(x - w / 2, y, z - d / 2), (x - w / 2, y, z + d / 2), (x + w / 2, y, z + d / 2), (x + w / 2, y, z - d / 2)]], METRES)


def _garden():
    """What grows inside the plaza, and around the houses."""
    leaves, parts = Leaves(71), []
    rng = leaves.rng
    # The lemon tree, in its round bed.
    x, z = LEMON
    parts += ring_planter(LEMON, 2.1, 0.5)
    parts += tree(leaves, (x, 0.45, z), "lemon", 3.7, (1.75, 1.35, 1.75), 126, 0.95, 4, 0.13, 0.15)
    for i in range(34):
        a, r = i * 2.4, 1.6 * np.sqrt((i + 0.5) / 34)
        leaves.tuft(("herb", "daisy", "grass", "fern")[i % 4], (x + np.cos(a) * r, 0.46, z + np.sin(a) * r), rng.uniform(0.34, 0.5))
    lemon = sphere((0, 0, 0), 0.075, 6) * [1.0, 1.35, 1.0]
    parts.append(faces("lemon_skin" + THING + "lemon", lemon + [x + 1.05, 2.45, z - 1.05], METRES))
    parts.append(tube("bark" + THING + "lemon", [(x + 1.05, 2.53, z - 1.05), (x + 0.95, 2.75, z - 0.95)], 0.012, 4))
    # The trees for shade, each one in a box with a seat around.
    for i, (x, z, side) in enumerate(SHADE):
        parts += houses.piece("curb", translation(x, 0, z)) + [_earth(x, z, side - 0.5, side - 0.5, 0.44)]
        parts += tree(leaves, (x, 0.4, z), ("olive", "broad")[i], 6.6, (3.1, 1.7, 3.1), 216, 1.40, 5, 0.2, 0.3)
        for k in range(16):
            leaves.tuft(("fern", "herb", "grass")[k % 3], (x + rng.uniform(-0.8, 0.8), 0.44, z + rng.uniform(-0.8, 0.8)), rng.uniform(0.4, 0.6))
    # The beds of flowers.
    w, h, d = FLOWER_BOX
    for x, z, degrees, kinds in FLOWERS:
        own = Leaves(int(abs(x * 7 + z)))
        own.bed((*kinds, kinds[0], "grass"), (-w / 2 + 0.22, h - 0.1, -d / 2 + 0.22), (w - 0.44, 0, 0), (0, 0, d - 0.44), 46, 0.52, 0.2)
        parts += placed(houses.piece("bed") + [_earth(0, 0, w - 0.3, d - 0.3, h - 0.08), own.part()], _at(x, z, degrees))
    _litter(leaves)
    # Behind the houses, and in the corners.
    for x, z, high, wide in ((-30.4, -18.6, 11.5, 1.0), (-30.6, 6.3, 12.0, 1.1), (30.6, -6.3, 11.8, 1.05), (30.4, 18.7, 11.0, 1.0), (-8.0, -33.2, 9.6, 0.9),
                             (8.1, -33.4, 10.2, 0.95), (-22.6, -34.2, 10.5, 1.0), (-24.6, -34.0, 8.6, 0.85), (22.8, -34.0, 11.0, 1.0), (24.8, -33.8, 8.8, 0.85),
                             (-23.0, 34.0, 10.0, 1.0), (23.0, 34.0, 10.6, 1.0), (8.0, 33.4, 9.4, 0.9), (-8.0, 33.4, 9.8, 0.9)):
        parts += cypress(leaves, (x, 0, z), high, wide)
    for i, (x, z, high, size) in enumerate(((-31.8, -8.5, 8.6, 3.4), (31.8, 4.5, 8.8, 3.6), (-31.5, 18.5, 8.8, 3.2), (31.6, -19.0, 9.0, 3.4), (-5.5, -36.4, 9.2, 3.2), (5.8, -36.4, 9.6, 3.4),
                                            (-6.0, 36.2, 8.8, 3.2), (6.0, 36.2, 9.0, 3.2), (15.0, -36.6, 7.6, 3.4))):
        parts += tree(leaves, (x, 0, z), ("broad", "blossom", "olive")[i % 3], high, (size, size * 0.62, size), 132, 1.75, 5, 0.24, 0.3)
    # The strips of grass by the houses, with bushes between one and the next.
    for sx in (-1, 1):
        for z in np.arange(-29.0, 29.1, 0.62):
            if rng.random() < 0.8 and not _is_way(sx * (FRONT_X - 0.8), z):
                leaves.tuft(("grass", "daisy", "fern", "grass", "lavender")[rng.integers(5)], (sx * (FRONT_X - rng.uniform(0.3, 1.0)), 0, z), rng.uniform(0.3, 0.55))
        for z in (-1.5 * SLOT, -0.5 * SLOT, 0.5 * SLOT, 1.5 * SLOT):
            for dz in (-0.95, 0.95):
                leaves.crown("round", (sx * (FRONT_X - 0.55), 0.5, z + dz), (0.62, 0.72, 0.62), 30, 0.62, hole=0.4)
    for sz in (-1, 1):
        for x in np.arange(-25.0, 25.1, 0.62):
            if abs(x) > 7.0 and rng.random() < 0.8 and not _is_way(x, sz * (FRONT_Z - 0.8)):
                leaves.tuft(("grass", "bell", "fern", "grass", "daisy")[rng.integers(5)], (x, 0, sz * (FRONT_Z - rng.uniform(0.3, 1.0))), rng.uniform(0.3, 0.55))
        for x in (-23.6, -8.0, 8.0, 23.6):
            leaves.crown("round" if abs(x) > 10 else "blossom", (x, 1.0, sz * (FRONT_Z + 0.1)), (1.2, 1.35, 0.8), 60, 0.8, hole=0.4)
    return parts + [leaves.part()]


#: Where the robots that water go, as src/levels/plaza_life.gd has them: the side, and from where to where in z. Their lane is from where one
#: walks to where the plants start, and as high as they are.
GARDENERS = ((-1, -26.8, -23.4), (1, 9.3, 15.4), (-1, -3.9, 1.0), (1, -15.9, -10.2))
LANE, LANE_HIGH = (24.48, 25.36), 1.45
#: How far the can goes ahead of them.
LANE_AHEAD = 0.9


def _clear_lanes(parts):
    """Nothing grows over the lanes of the robots: each leaf that comes into one is left out."""
    for part in parts:
        if not part.material.startswith(LEAVES):
            continue
        corners, label = part.p[part.tris], play.pieces_of(part)
        low, high, taken = corners.min(1), corners.max(1), np.zeros(label.max() + 1, bool)
        for side, start, end in GARDENERS:
            near, far = (low[:, 0], high[:, 0]) if side > 0 else (-high[:, 0], -low[:, 0])
            within = (near < LANE[1]) & (far > LANE[0]) & (low[:, 2] < end + LANE_AHEAD) & (high[:, 2] > start - LANE_AHEAD)
            taken[label[within & (low[:, 1] < LANE_HIGH) & (high[:, 1] > 0.06)]] = True
        part.tris = part.tris[~taken[label]]
    return parts


def _litter(leaves):
    """What nobody has swept: petals and leaves on the stones, and grass that comes up between them."""
    rng = leaves.rng
    flat = lambda kind, x, z, size: leaves.card(kind, (x, 0.012, z), (np.cos(a), 0, np.sin(a)), (np.sin(a), 0, -np.cos(a)), size, size, (0, 1, 0))
    heaps = [(x, z, 3.6, kind, 5) for (x, z, _), kind in zip(SHADE, ("petals", "petals"))] + [(*LEMON, 4.0, "petals", 5)]
    heaps += [(x, z, 3.2, "petals", 8) for x, z in ((21.5, 5.6), (-6.5, -26.5), (7.6, -26.8), (-21.6, 5.0), (0.0, 26.5), (-22.0, 21.0), (21.5, -14.0))]
    for x, z, wide, kind, count in heaps:
        for _ in range(count):
            a, r = rng.uniform(0, 6.28), wide * np.sqrt(rng.uniform(0.1, 1.0))
            px, pz = x + np.cos(a) * r, z + np.sin(a) * r
            a = rng.uniform(0, 6.28)
            flat(kind, px, pz, rng.uniform(1.0, 1.7))
    # The wind leaves them along the kerbs, on the side away from the sun.
    for x, z, wide in [(x, z, side / 2 + 1.5) for x, z, side in SHADE] + [(*LEMON, 3.65), (*FOUNTAIN, 4.9)]:
        for _ in range(11):
            a = rng.normal(-0.6, 0.55)
            px, pz = x + np.cos(a) * (wide + rng.uniform(0, 0.25)), z + np.sin(a) * (wide + rng.uniform(0, 0.25))
            a = rng.uniform(0, 6.28)
            flat("petals", px, pz, rng.uniform(0.6, 1.0))
    # At the foot of the beds, where nobody treads on it.
    w, _, d = FLOWER_BOX
    for x, z, degrees, _ in FLOWERS:
        place = _at(x, z, degrees)
        for _ in range(15):
            along, side = rng.uniform(-1, 1), rng.choice([-1, 1])
            u, v = (along * w / 2, side * (d / 2 + 0.06)) if rng.random() < 0.7 else (side * (w / 2 + 0.06), along * d / 2)
            leaves.tuft("grass", (place @ (u, 0, v, 1))[:3], rng.uniform(0.18, 0.34))


def _is_way(x, z):
    """Before the doors nothing grows."""
    return any(abs(x - a) < 1.5 and abs(z - b) < 1.7 for a, b in DOORS)


def _fountain():
    """Its stone and its still water. What runs is in src/levels/plaza_life.gd."""
    x, z = FOUNTAIN
    angles = np.arange(24) / 24 * 2 * np.pi
    ring = np.c_[np.cos(angles), np.zeros(24), np.sin(angles)]
    still = [(ring * r + [0, y, 0])[::-1] for r, y in ((1.5, 0.36), (0.80, 1.155), (0.36, 1.765))]
    return placed(houses.piece("basin") + houses.piece("bowl") + [faces("water", still, METRES)], translation(x, 0, z))


def _lamps():
    parts = []
    for x, z in LAMPS:
        parts += houses.piece("post", translation(x, 0, z)) + [faces("bulb", sphere((x, 2.0, z), 0.165, 4), METRES)]
    return parts


def _hive():
    """A tower of boxes with a roof, on legs."""
    x, z = HIVE
    parts = []
    for i, material in enumerate(("cloth_white", "cloth_yellow", "cloth_white")):
        parts += _box(material, 0, 0.42 + i * 0.3, 0, 0.62, 0.285, 0.56, METRES, 0.015)
        parts += _box(EDGE, 0, 0.55 + i * 0.3, 0.285, 0.2, 0.05, 0.03)
    parts += _box("glaze", 0, 1.32, 0, 0.74, 0.07, 0.68, METRES, 0.02) + _box("planks", 0, 0.38, 0.12, 0.7, 0.04, 0.84, TIMBER_METRES)
    parts += _box("pane", 0, 0.45, 0.283, 0.36, 0.035, 0.01)
    for a in (-0.27, 0.27):
        for b in (-0.22, 0.4):
            parts += _box("planks", a, 0, b, 0.07, 0.4, 0.07, TIMBER_METRES)
    return placed(parts, _at(x, z, 125))


def _wheel(x, radius):
    a = np.arange(17) / 16 * 2 * np.pi
    round_ = lambda r: np.stack([x + np.cos(a) * r, radius + np.sin(a) * r, a * 0], 1)
    spokes = [tube("metal_white", [round_(radius)[i], round_(radius)[i + 8]], 0.006, 3) for i in range(0, 8, 2)]
    return [tube(DARK, round_(radius), 0.022, 5), *spokes]


def _bicycle(color, basket=True):
    """Along X, 1.7 m, leaning a little on what is behind it."""
    pipe = lambda *points, material=color, r=0.02: tube(material, points, r, 6)
    parts = _wheel(-0.52, 0.33) + _wheel(0.52, 0.33)
    parts += [pipe((-0.52, 0.33, 0), (-0.12, 0.30, 0)), pipe((-0.52, 0.33, 0), (-0.22, 0.74, 0)), pipe((-0.12, 0.30, 0), (-0.25, 0.86, 0)),
              pipe((-0.12, 0.30, 0), (0.36, 0.72, 0)), pipe((-0.22, 0.74, 0), (0.33, 0.80, 0)), pipe((0.52, 0.33, 0), (0.30, 0.98, 0)),
              pipe((0.25, 1.0, -0.26), (0.30, 1.0, 0.0), (0.25, 1.0, 0.26), material=DARK, r=0.016)]
    parts += _box("planks", -0.27, 0.86, 0, 0.26, 0.06, 0.14, TIMBER_METRES, 0.03) + _box(DARK, -0.12, 0.22, 0.07, 0.1, 0.16, 0.02)
    if basket:
        parts += _box("planks", 0.56, 0.74, 0, 0.3, 0.2, 0.3, TIMBER_METRES)
    return parts


def _crate(x, y, z, fruit=None):
    # A board is what is seen of it: its two faces and its upper edge.
    quads = []
    for low in (0.02, 0.12, 0.22):
        for along, across, half, off in (((1, 0, 0), (0, 0, 1), 0.28, 0.19), ((0, 0, 1), (1, 0, 0), 0.19, 0.27)):
            along, across, up = np.array(along, float) * half, np.array(across, float), np.array([0, 0.08, 0])
            for side in (-1, 1):
                inner, outer = (np.array([x, y + low, z]) + across * side * (off + d) for d in (-0.01, 0.01))
                a = along * side * np.sign(np.cross(along, up) @ across)
                quads += [[outer - a, outer + a, outer + a + up, outer - a + up], [inner + a, inner - a, inner - a + up, inner + a + up],
                          [outer - a + up, outer + a + up, inner + a + up, inner - a + up]]
    parts = [faces("planks", quads, TIMBER_METRES)]
    parts += _box("planks", x, y, z, 0.54, 0.02, 0.36, TIMBER_METRES)
    if fruit:
        for i in range(12):
            ball = sphere((x - 0.2 + (i % 4) * 0.13, y + 0.25 + (i % 3) * 0.02, z - 0.11 + (i // 4) * 0.11), 0.068, 4)
            # Its lower half is between the others.
            parts.append(faces(fruit, ball[ball[:, :, 1].mean(1) > y + 0.25 + (i % 3) * 0.02], METRES))
    return parts


def _ladder(high):
    parts = [part for x in (-0.21, 0.21) for part in prism("planks", [(-0.03, -0.02), (0.03, -0.02), (0.03, 0.02), (-0.03, 0.02)], (x, 0, 0), (1, 0, 0), (0, 0, 1), (0, high, 0), TIMBER_METRES)]
    for i in range(int(high / 0.32)):
        parts += _box("planks", 0, 0.25 + i * 0.32, 0, 0.42, 0.04, 0.03, TIMBER_METRES)
    return parts


def _watering_can(color):
    parts = [lathe(color, [(0.0, 0.0), (0.11, 0.0), (0.10, 0.22), (0.085, 0.22), (0.085, 0.16), (0.0, 0.16)], 12, METRES)]
    return placed(parts, _standing()) + [tube(color, [(0.09, 0.06, 0), (0.22, 0.17, 0), (0.30, 0.27, 0)], 0.016, 6), tube(color, [(-0.09, 0.05, 0), (-0.19, 0.12, 0), (-0.16, 0.24, 0), (-0.02, 0.27, 0)], 0.011, 5)]


def _clutter():
    """What people leave before their houses and beside the flowers, out of the way of who walks."""
    lean = lambda degrees: np.array([[1, 0, 0, 0], [0, np.cos(np.radians(degrees)), -np.sin(np.radians(degrees)), 0], [0, np.sin(np.radians(degrees)), np.cos(np.radians(degrees)), 0], [0, 0, 0, 1]], float)
    w, e, n, s = (lambda z, off=0.4: _at(-FRONT_X + off, z, 90)), (lambda z, off=0.4: _at(FRONT_X - off, z, 270)), (lambda x, off=0.4: _at(x, -FRONT_Z + off, 0)), (lambda x, off=0.4: _at(x, FRONT_Z - off, 180))
    parts = []
    for at, color, basket in ((w(-28.4, 0.98), "door_yellow", True), (e(-22.0, 0.98), "door_green", True), (e(4.0, 0.98), "door_blue", False), (s(19.3, 0.98), "cloth_rose", True)):
        parts += placed(_bicycle(color, basket), at @ lean(-4))
    for at, high in ((w(16.6, 0.75), 2.7), (e(-17.4, 0.8), 3.0), (n(-9.3, 0.6), 2.4)):
        parts += placed(_ladder(high), at @ lean(-12))
    fruit = ("lemon_skin", "clay", None)
    for i, at in enumerate((w(9.2), e(-4.6), e(21.6), n(-19.6), s(-11.4), s(12.0))):
        parts += placed(_crate(0, 0, 0, None) + _crate(0.05, 0.32, 0.02, fruit[i % 3]) + _crate(0.62, 0, 0.04, fruit[(i + 1) % 3]), at)
    for i, (x, z, degrees) in enumerate(((-25.6, 14.4, 40), (25.7, -10.0, 220), (9.84, 13.9, 90))):
        parts += placed(_watering_can(("door_yellow", "cloth_rose", "glaze")[i]), _at(x, z, degrees))
    # Against the beds, or one would walk through them.
    for (x, z, degrees, _), color, u in zip(FLOWERS[::2], ("glaze", "cloth_rose", "glaze"), (-1.2, -1.1, 0.9)):
        parts += placed(_watering_can(color), _at(x, z, degrees) @ translation(u, 0, FLOWER_BOX[2] / 2 + 0.13))
    parts += placed(_watering_can("door_yellow"), _at(*HIVE, 125) @ translation(0.53, 0, 0.1) @ _at(0, 0, 90))
    # Before the goal, a ball in its corner.
    parts.append(faces("chalk", sphere((-FRONT_X + 0.5, 0.13, -SLOT - 3.2), 0.13, 8), METRES))
    return parts


DOORS = ((-FRONT_X, -2 * SLOT), (-FRONT_X, -1.4), (-FRONT_X, SLOT), (-FRONT_X, 2 * SLOT + 1.8), (FRONT_X, -2 * SLOT - 1.5), (FRONT_X, -SLOT + 1.6), (FRONT_X, -1.2),
         (FRONT_X, 2 * SLOT), (-15.0, -FRONT_Z), HOME, (-16.5, FRONT_Z), (15.0, FRONT_Z))


class Paving(Ground):
    """The floor of the plaza, and the grass that goes on behind its walls: the camera looks over them from the corners."""

    def __init__(self):
        low, high = (-FRONT_X - 2.0, -FRONT_Z - 2.0), (FRONT_X + 2.0, FRONT_Z + 2.0)
        self.pieces = [sheet("slabs", (low[0], 0, low[1]), (0, 0, high[1] - low[1]), (high[0] - low[0], 0, 0), PAVING_METRES)]

    def parts(self):
        pieces = super().parts()
        # A little lower, for the floor of what has a room behind.
        (x0, z0), (x1, z1), (x, z) = (-FRONT_X - 2.0, -FRONT_Z - 2.0), (FRONT_X + 2.0, FRONT_Z + 2.0), FOOT
        for a, b, c, d in ((-x, -z, x, z0), (-x, z1, x, z), (-x, z0, x0, z1), (x1, z0, x, z1)):
            pieces.append(sheet("turf" + FLOOR, (a, BEHIND, b), (0, 0, d - b), (c - a, 0, 0), TURF_METRES))
        for part in pieces:
            part.uv[:] = part.p[:, [0, 2]] / (TURF_METRES if part.material.startswith("turf") else PAVING_METRES)
        return pieces


def _floor():
    ground, x, z = Paving(), FRONT_X, FRONT_Z
    # Grass by the houses, with an edge of stone, cut by the way to each door.
    for a, b in (((-x - 2, -z - 2), (-x + 1.25, z + 2)), ((x - 1.25, -z - 2), (x + 2, z + 2)), ((-x + 1.25, -z - 2), (x - 1.25, -z + 1.25)), ((-x + 1.25, z - 1.25), (x - 1.25, z + 2))):
        ground.lay([a, (b[0], a[1]), b, (a[0], b[1])], "turf")
    inner_x, inner_z = x - 1.25, z - 1.25
    for a, b in (((-1, -1), (-1, 1)), ((1, -1), (1, 1)), ((-1, -1), (1, -1)), ((-1, 1), (1, 1))):
        ground.strip([(a[0] * inner_x, a[1] * inner_z), (b[0] * inner_x, b[1] * inner_z)], 0.22, "stone_edge")
    for px, pz in (*DOORS, (0.0, -z), (0.0, z)):
        wide = 2.6 if px == 0.0 else 1.15
        if abs(px) == x:
            ground.lay([(np.sign(px) * (x + 2), pz - wide), (np.sign(px) * (x - 1.4), pz - wide), (np.sign(px) * (x - 1.4), pz + wide), (np.sign(px) * (x + 2), pz + wide)], "slabs_pale")
        else:
            ground.lay([(px - wide, np.sign(pz) * (z + 2)), (px - wide, np.sign(pz) * (z - 1.4)), (px + wide, np.sign(pz) * (z - 1.4)), (px + wide, np.sign(pz) * (z + 2))], "slabs_pale")
    # Before the goal there is no grass.
    ground.lay([(-x - 1, -SLOT - 5.0), (-x + 1.4, -SLOT - 5.0), (-x + 1.4, -SLOT + 5.0), (-x - 1, -SLOT + 5.0)], "slabs_pale")
    # The round ones: they change the square where they are, so they come before what ends at them.
    ground.pad(*FOUNTAIN, [(4.7, "stone_edge"), (4.5, "glaze"), (4.24, "stone_edge"), (4.12, "slabs_pale"), (3.1, "glaze"), (3.0, "slabs"), (2.2, "stone_edge"), (2.08, "slabs_pale")], 48)
    ground.pad(*LEMON, [(3.5, "stone_edge"), (3.3, "turf")], 40)
    for tx, tz, side in SHADE:
        ground.pad(tx, tz, [(side / 2 + 1.35, "stone_edge"), (side / 2 + 1.2, "turf")], 32)
    # The ways, of paler stone, from door to door, with a line of tiles at each side. They end at the round one.
    fx, fz = FOUNTAIN
    for a, b, wide in (((0, -z + 1.4), (0, fz - 4.55), 3.0), ((0, fz + 4.55), (0, z - 1.4), 3.0), ((-x + 1.4, 0), (fx - 4.5, 0), 2.4), ((fx + 4.5, 0), (x - 1.4, 0), 2.4)):
        ground.strip([a, b], wide, "slabs_pale")
        for side in (-1, 1):
            off = np.array([side * 1.72, 0] if wide == 3.0 else [0, side * 1.42])
            # Under the round one, they start further back.
            back = 0.35 * np.sign(np.subtract(b, a))
            ends = np.add(a, off) - (back if a[0] ** 2 + a[1] ** 2 < 40 else 0), np.add(b, off) + (back if b[0] ** 2 + b[1] ** 2 < 40 else 0)
            ground.strip(ends, 0.14, "glaze")
    # The field of the children, painted before the goal.
    line = lambda points: ground.strip(points, 0.09, "chalk")
    gx, gz = -x + 1.5, -SLOT
    line([(gx, gz - 4.4), (gx + 5.0, gz - 4.4), (gx + 5.0, gz + 4.4), (gx, gz + 4.4)])
    # Water, in a channel that nobody has to jump: from the fountain to the lemon tree.
    way = np.array(LEMON) - FOUNTAIN
    way /= np.hypot(*way)
    ends = [np.array(FOUNTAIN) + way * 4.62, np.array(LEMON) - way * 3.4]
    for width, material in ((0.86, "stone_edge"), (0.54, "glaze"), (0.42, "water")):
        ground.strip(ends, width, material)
    # Something that the children have painted.
    hx, hz = -7.4, 22.0
    for i, (a, b) in enumerate(((-0.35, 0.35), (-0.35, 0.35), (-0.7, 0.0), (0.0, 0.7), (-0.35, 0.35), (-0.7, 0.0), (0.0, 0.7), (-0.35, 0.35))):
        row = (0, 1, 2, 2, 3, 4, 4, 5)[i] * 0.72
        ground.strip([(hx + a, hz - row), (hx + b, hz - row), (hx + b, hz - row - 0.7), (hx + a, hz - row - 0.7), (hx + a, hz - row)], 0.05, "chalk")
    return ground.parts()


def _noise(x, z, metres, seed):
    """Around 0, up to 1: soft spots of that size."""
    count = int(2 * FLOOR_HALF / metres) + 3
    values = np.random.default_rng(seed).uniform(-1, 1, (count, count))
    a, b = (x + FLOOR_HALF) / metres, (z + FLOOR_HALF) / metres
    i, j = np.clip(a.astype(int), 0, count - 2), np.clip(b.astype(int), 0, count - 2)
    a, b = a - i, b - j
    a, b = a * a * (3 - 2 * a), b * b * (3 - 2 * b)
    return (values[j, i] * (1 - a) + values[j, i + 1] * a) * (1 - b) + (values[j + 1, i] * (1 - a) + values[j + 1, i + 1] * a) * b


def worn(points):
    """The colour of the stones on the floor, by where they are: pale where everybody walks, and with moss at the foot of
    what stands there."""
    x, z = points[:, 0], points[:, 2]
    rough = _noise(x, z, 1.1, 1) * 0.5 + _noise(x, z, 0.45, 2) * 0.35 + _noise(x, z, 0.22, 3) * 0.25
    away = np.full(len(x), 99.0)
    for px, pz, degrees, _ in FLOWERS:
        a = np.radians(degrees)
        u, v = (x - px) * np.cos(a) - (z - pz) * np.sin(a), (x - px) * np.sin(a) + (z - pz) * np.cos(a)
        away = np.minimum(away, np.hypot(np.maximum(np.abs(u) - FLOWER_BOX[0] / 2, 0), np.maximum(np.abs(v) - FLOWER_BOX[2] / 2, 0)))
    for px, pz, wide in [(px, pz, side / 2 + 1.35) for px, pz, side in SHADE] + [(*LEMON, 3.5), (*FOUNTAIN, 2.2), (*HIVE, 1.0)] + [(px, pz, 0.1) for px, pz in LAMPS]:
        away = np.minimum(away, np.maximum(np.hypot(x - px, z - pz) - wide, 0) + (0.4 if wide < 0.5 else 0.0))
    away = np.minimum(away, np.minimum(FRONT_X - 1.3 - np.abs(x), FRONT_Z - 1.3 - np.abs(z)).clip(0))
    trodden, turn_aside = np.zeros(len(x)), _noise(x, z, 5.0, 7) * 0.7 + rough * 0.3
    ways = [((0, -FRONT_Z), (0, FRONT_Z), 1.5), ((-FRONT_X, 0), (FRONT_X, 0), 1.2)]
    ways += [(door, to, 0.7) for door, to in ((door, min(((0, door[1] * 0.7), (door[0] * 0.55, 0), TABLE), key=lambda at: np.hypot(at[0] - door[0], at[1] - door[1]))) for door in DOORS)]
    ways += [((HOME[0], HOME[1]), (0, -8), 0.8), ((-9, 12), (0, 2), 0.8)]
    for a, b, wide in ways:
        a, b = np.array(a, float), np.array(b, float)
        t = np.clip(((x - a[0]) * (b - a)[0] + (z - a[1]) * (b - a)[1]) / ((b - a) @ (b - a)), 0, 1)
        d = np.hypot(x - a[0] - t * (b - a)[0], z - a[1] - t * (b - a)[1])
        trodden = np.maximum(trodden, np.exp(-(np.maximum(d + turn_aside * wide - wide * 0.4, 0) / wide) ** 2))
    moss = np.clip(1.15 - away / 1.5 + rough * 0.9, 0, 1) * (1 - 0.8 * trodden) * (np.maximum(np.abs(x) - FRONT_X, np.abs(z) - FRONT_Z) < -1.35)
    # Some in the open too, where nobody goes.
    moss = np.maximum(moss, np.clip((_noise(x, z, 6.0, 5) + rough * 0.7 - 0.55) * 1.6, 0, 0.75) * (1 - trodden))
    grey = (1.0 + 0.09 * _noise(x, z, 5.0, 6) + 0.07 * rough) * (0.92 + 0.14 * trodden)
    # Never less light than a plain floor would have: what is trodden is lighter, and that is all.
    return 1.05 * grey[:, None] * (1 + moss[:, None] * (np.array([0.62, 0.78, 0.50]) - 1))


def _around():
    """A garden wall between the houses, and what closes the view under the screens."""
    parts = []
    x, z = FRONT_X + 1.1, FRONT_Z + 1.1
    for corner, along in (((-x, 0, z), (0, 0, -2 * z)), ((x, 0, -z), (0, 0, 2 * z)), ((-x, 0, -z), (2 * x, 0, 0)), ((x, 0, z), (-2 * x, 0, 0))):
        count = 26
        for i in range(count):
            step = np.asarray(along, float) / count
            middle = np.add(corner, step * (i + 0.5))
            if middle[2] < -z + 0.1 and (abs(middle[0]) < 5.8 or abs(middle[0] - HOME[0]) < 4.8):
                # Here are the chamber of the hatch and the room of house 41.
                continue
            parts.append(sheet("stucco_white", np.add(corner, step * i), step, (0, 2.9, 0), METRES))
            out = np.array([-step[2], 0, step[0]]) / np.linalg.norm(step)
            parts += prism("clay", [(-0.1, 2.9), (0.14, 2.9), (0.14, 3.08), (-0.1, 3.08)], np.add(corner, step * i), out, (0, 1, 0), step, METRES, i in (0, count - 1))
    return parts


def _shades():
    """Cloth against the sun, before some of the houses."""
    parts = []
    for x, z, color in ((FRONT_X - 1.15, 3.4, "cloth_blue"), (-FRONT_X + 1.15, 8.6, "cloth_yellow"), (-20.3, -FRONT_Z + 1.2, "cloth_teal"), (21.6, FRONT_Z - 1.2, "cloth_rose")):
        parts += houses.piece("parasol", translation(x, 0, z), color)
    return parts


def _one_stucco(part):
    """All the walls share a material: their color goes with their light."""
    name, mark, thing = part.material.partition(THING)
    if not name.startswith("stucco_"):
        return part
    part.material = "stucco_white" + mark + thing
    return tinted([part], (np.array(MATERIALS[name][1]["tint"]) / MATERIALS["stucco_white"][1]["tint"]) ** 2.2)[0]


def compose():
    parts = _shades() + _floor() + _around() + _ribs() + _houses() + _strings() + _speakers() + _table() + _garden() + _hive() + _fountain() + _lamps() + _clutter()
    parts += placed(_goal(), _at(-FRONT_X, -SLOT, 90)) + placed(_greenhouse(), _at(FRONT_X, SLOT, 270))
    parts += placed(_airlock(), _at(0, -FRONT_Z, 0)) + placed(_gate(), _at(0, FRONT_Z, 180))
    for x, z, degrees in BENCHES:
        parts += placed(houses.bench(), _at(x, z, degrees))
    # Notes on the door by the table and on the wall of the goal, for the story.
    for at, degrees in (((FRONT_X - 0.12, 1.55, -2.7), 270), ((-FRONT_X + 0.03, 1.75, -SLOT - 3.4), 90)):
        for i in range(3):
            parts += placed([houses.quad(("chalk", "cloth_yellow", "chalk")[i] + THING + "notes", 0, 0, 0.2, 0.26, 0.0)],
                            translation(*at) @ turn(degrees) @ translation(i * 0.25, (i % 2) * 0.07, 0.01))
    return [_one_stucco(part) for part in _clear_lanes(parts) if len(part.tris)]


def solids():
    def box(x, z, degrees, w, h, d, y=0.0):
        return _at(x, z, degrees) @ translation(0, y + h / 2, 0), np.array([w, h, d], float)

    boxes = [box(*TABLE, 0, 1.24, 0.84, TABLE_LONG), box(*HIVE, 125, 0.8, 1.4, 0.95), box(*SPEAKER, 20, 0.6, 2.5, 0.5)]
    boxes += [box(*FOUNTAIN, turned, 3.3, 0.48, 3.3) for turned in (0, 45)] + [box(*FOUNTAIN, 0, 1.1, 1.4, 1.1)]
    boxes += [box(x, z, 0, 0.3, 2.2, 0.3) for x, z in LAMPS]
    # A round bed: two squares.
    boxes += [box(*LEMON, turned, 3.9, 0.5, 3.9) for turned in (0, 45)] + [box(*LEMON, 0, 0.5, 2.4, 0.5)]
    for x, z, side in SHADE:
        boxes += [box(x, z, 0, side + 0.1, 0.58, side + 0.1), box(x, z, 0, 0.6, 5.4, 0.6)]
    w, h, d = FLOWER_BOX
    boxes += [box(x, z, degrees, w, h, d) for x, z, degrees, _ in FLOWERS]
    boxes += [(_at(x, z, degrees) @ translation(0, 0.475, 0.17), np.array([1.7, 0.95, 0.56])) for x, z, degrees in BENCHES]
    return boxes + room_boxes((-WALK_X - 1.2, 0, -WALK_Z - 1.2), (WALK_X + 1.2, 20.0, WALK_Z + 1.2))


def _sun(day):
    way = SUNS[day] / np.linalg.norm(SUNS[day])
    side = np.cross(way, (0, 1, 0))
    side /= np.linalg.norm(side)
    up = np.cross(side, way)
    far, size = way * 150.0, 5.0
    corners = window_light(far - side * size - up * size, side * 2 * size, up * 2 * size)
    normal = np.cross(corners[0, 1] - corners[0, 0], corners[0, 2] - corners[0, 0])
    return corners if normal @ way < 0 else corners[:, ::-1]


#: The light of each hour: of the sun, of the screens overhead, and of the ones low at each side (west, east, north, south).
LIGHT = {False: ((1.0, 0.62, 0.36), 1100.0, (0.55, 0.56, 1.0), 0.17, ((1.0, 0.56, 0.42), 0.40), ((0.46, 0.50, 1.0), 0.20), ((0.80, 0.58, 0.78), 0.20), ((0.60, 0.54, 0.90), 0.20)),
         True: ((1.0, 0.83, 0.54), 1350.0, (0.72, 0.82, 1.0), 0.17, ((0.78, 0.88, 1.0), 0.20), ((1.0, 0.88, 0.70), 0.30), ((0.84, 0.90, 1.0), 0.24), ((0.82, 0.90, 1.0), 0.22))}


def emitters(parts, surfaces, day=False):
    lamps = Emitters()
    sun, power, above, amount, *sides = LIGHT[day]
    lamps.add(_sun(day), np.array(sun) * power, 48)
    lamps.add(panel((0, VAULT + 1.0, 0), FRONT_X, FRONT_Z), np.array(above) * amount, 40)
    x, z = FRONT_X + 7.0, FRONT_Z + 7.0
    for (color, energy), corner, along in zip(sides, ((-x, 4, z), (x, 4, -z), (-x, 4, -z), (x, 4, z)), ((0, 0, -2 * z), (0, 0, 2 * z), (2 * x, 0, 0), (-2 * x, 0, 0))):
        lamps.add(window_light(corner, along, (0, 9.0, 0)), np.array(color) * energy, 24)
    if not day:
        add_glowing(lamps, [part for part in parts if THING not in part.material], surfaces, 128)
    # The room, the chamber: their own lamps, also by day.
    lamps.add(panel((HOME[0], 2.7, HOME[1] - 2.5), 0.4, 0.4), np.array([1.0, 0.80, 0.58]) * 17.0, 12)
    lamps.add(panel((0.0, 3.7, -FRONT_Z - 2.4), 1.2, 1.4), np.array([1.0, 0.9, 0.75]) * 4.0, 12)
    return lamps


def can_walk(x, z):
    """src/levels/plaza.gd has the same limits."""
    return (np.abs(x) < WALK_X) & (np.abs(z) < WALK_Z)


def eyes():
    rng = np.random.default_rng(3)
    result = [(rng.uniform(-24, 24), rng.choice([0.6, 1.8, 3.0, 5.0]), rng.uniform(-29, 29)) for _ in range(70)]
    result += [(x, y, z) for x in (-15, 0, 15) for y in (8.0, 12.0) for z in (-26, -8, 8, 26)]
    # The room of house 41 and the chamber.
    hx, hz = HOME
    result += [(hx + dx, y, hz + dz) for dx, dz in ((-1.8, -0.8), (1.8, -0.8), (0.0, -1.2), (0.6, -3.0), (-0.4, -1.6)) for y in (0.8, 1.7, 2.4)]
    result += [(x, 1.7, -FRONT_Z - 1.0) for x in (-1.2, 0.0, 1.2)]
    return np.array(result)


#: A material with less triangles is one draw call, wherever one looks.
FEW = 6000
#: With more than these, a corner has its own: half of the floor is behind whoever looks at the other half.
CORNER = 500
#: See import_assets.py.
EYES = 3000


def edge_limit(points):
    ground = (points[:, 1] > BEHIND - 0.001) & (points[:, 1] < 0.001)
    near = (points[:, 1] < 5.0) & (np.abs(points[:, 0]) < FRONT_X + 1.5) & (np.abs(points[:, 2]) < FRONT_Z + 1.5)
    return np.where(ground, 6.0, np.where(near, 1.6, np.where(points[:, 1] < 9.0, 3.0, 4.0)))


def left_out(part):
    """What the low quality does without: the strings of lamps, the clothes and the beams from arch to arch, up there."""
    if part.material != "flat":
        return np.zeros(len(part.tris), bool)
    return (part.centers()[:, 1] > 7.0) & (play.piece_sizes(part, play.pieces_of(part))[:, 1] < 3.0)


#: The colors of the screens, from the horizon up. src/levels/plaza_sky.gdshader has the same.
SKIES = {False: ((1.0, 0.60, 0.40), (0.90, 0.52, 0.62), (0.42, 0.40, 0.72)), True: ((0.70, 0.88, 1.0), (0.34, 0.64, 0.97), (0.12, 0.38, 0.84))}


def seen_outside(_eye, directions, distances, day=False):
    low, middle, high = (np.array(color) ** 2.2 for color in SKIES[day])
    t = np.clip(directions[:, 1], 0, 1)[:, None]
    sky = low + (middle - low) * np.clip(t / 0.35, 0, 1) + (high - middle) * np.clip((t - 0.35) / 0.65, 0, 1)
    way = SUNS[day] / np.linalg.norm(SUNS[day])
    facing = np.clip(directions @ way, 0, 1)[:, None]
    sky = sky * 1.1 + facing ** 24 * np.array(LIGHT[day][0]) * 1.4 + (facing > 0.996) * np.array(LIGHT[day][0]) * 14.0
    return sky * (distances > 1e8)[:, None]

