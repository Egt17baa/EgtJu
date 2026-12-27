"""The maintenance dock: a small white workshop, where a robot slept next to its window.

The floor is at y = 0. The cradle of the robot is to the south (+Z), the door to the cargo deck to the north, the window to
the east and a rover that nobody finished repairing to the west. The room is made by code (see rooms.py and paint.py): its
walls bend into its ceiling, and nothing in it has a sharp corner. What stands on the floor is of the demo and of the MegaKit."""
import numpy as np

from .bake import Emitters
from .gltf import Part, scaling, translation, turn
from .outlines import faces, lathe, slab, tube
from .pieces import (DISC, DISC_LIGHT, FLOOR, NEON, add_glowing, backing, box_around, kit, lighter, loose, panel, placed, room_boxes, sheet,
                     sky_light, standing, wall_light, window_light)
from .paint import HEX_METRES, SHELL_METRES
from .rooms import circle, cushion, down, facing, line, lid, moulding, plate, reach, ring_line, rounded, swept, wall

FLOOR_HALF = 12.0
PANORAMA_EYE = (1.0, 2.2, 0.0)
#: A plain stretch of trim_misc_1: outside.py frames its things with it.
TRIM = (0.0, 0.885, 1.0, 0.915)
#: The planes of the walls, a little behind the solid ones, and the height of the ceiling.
WALL_X, WINDOW_X, SOUTH, NORTH, CEILING = 9.6, 9.8, 7.0, -7.05, 6.2
#: Where the walls begin to bend, and how round they are.
BEND, CURVE = 4.3, 1.9
#: The room goes in three stretches along Z, with a hoop between them.
BAY, HOOPS = 5.0, (-2.5, 2.5)
#: Of each window: half of its width, its sill, its top and its corners. The sky is painted at SKY_X (src/levels/dock.gd).
WINDOW, SKY_X = (2.08, 0.95, 4.08, 0.5), 10.6

WHITE, TEAL, DARK, JOINT, HONEY, TIN, SCREEN = "shell_white", "dock_teal", "dock_dark", "dock_joint", "dock_honey", "dock_tin", "kit_screen"
CREAM, WARM, COVE, MINT, WET = "dock_cream", "dock_warm_lamp", "dock_cove", "dock_mint", "hex_floor"
#: The plates of the walls are larger than those of the sheet.
M = SHELL_METRES * 1.35

RESTYLED = {
    NEON: dict(glow=(0.10, 0.92, 0.80), energy=1.2),
    "scifi_car": dict(used=0.3, faded=0.0), "mid_cargo_box": dict(faded=0.1, used=0.5, tint=(0.95, 1.05, 1.1)),
    "MI_Trim_02": dict(tint=(0.62, 0.86, 0.88), used=0.3), "MI_Trim_01": dict(tint=(0.9, 0.96, 1.0), used=0.3),
    "MI_Trim_03": dict(tint=(0.98, 0.97, 0.94), used=0.25), "shell_white": dict(used=0.1, tint=(0.92, 0.87, 0.79)),
}
OWN = {
    TEAL: ("shell_white", dict(tint=(0.10, 0.44, 0.47), used=0.25, mirror=0.8)),
    DARK: ("paint_white", dict(color=(0.13, 0.17, 0.20), roughness=0.55)),
    JOINT: ("rubber", dict(color=(0.07, 0.085, 0.10), roughness=0.7)),
    HONEY: ("paint_white", dict(color=(0.99, 0.62, 0.20), roughness=0.62)),
    CREAM: ("paint_white", dict(color=(0.88, 0.83, 0.75), roughness=0.38)),
    TIN: ("paint_white", dict(color=(0.60, 0.65, 0.68), roughness=0.3, metallic=1.0)),
    WARM: ("work_lamp", dict(glow=(1.0, 0.80, 0.52), energy=1.7, power=3.0)),
    COVE: ("slope_lamp", dict(glow=(1.0, 0.97, 0.90), energy=1.7, power=1.5)),
    # Thin light where a curve is too tight for a line of neon, whose glow is a metre wide to each side.
    MINT: ("slope_lamp", dict(glow=(0.10, 0.92, 0.78), energy=1.6, power=1.0)),
}

ROVER = ("scificar_body.001", "scificar_bodydoor.001", "scificar_dump.001", "scificar_dumpdoor.001")
CRATE, TALL, GREEN = ("prop_cargobox5a.019",), ("prop_cargobox3.021",), ("prop_cargobox4.019", "prop_cargobox3lid.020")
#: What stands on the floor: pieces, x, y, z and the turn in degrees.
COVER = (
    (ROVER, -7.3, 0.0, -1.9, 0),
    (CRATE, 5.8, 0.0, -4.9, 8), (TALL, 7.9, 0.0, -4.6, 0),
    (GREEN, 5.7, 0.83, -4.9, 95),
    (("prop_gastriple.009",), -9.1, 0.0, 4.4, 90), (("prop_barrel3.013",), -8.9, 0.0, 6.2, 0),
    (("prop_barrel2.006",), -8.1, 0.0, 6.7, 0),
    (("prop_tripodlight.002",), -3.9, 0.0, -5.6, 60),
    (("prop_barrelcart.002",), 8.8, 0.0, 6.4, 200),
)
#: The same, with pieces of the MegaKit. The ones that lie flat are not solid.
KIT_COVER = (("Prop_Computer", 3.1, 0.0, 6.5, 180), ("Prop_Chest", -4.6, 0.0, 6.6, 180),
             ("Prop_Cable_3", 1.4, 0.0, 5.6, 60), ("Prop_Cable_1", -2.4, 0.0, 6.2, 20))
FLAT_COVER = ("Prop_Cable_3", "Prop_Cable_1")

#: The cradle: height of its middle and radius of its mouth, and where the robot stands in front of it (z).
CRADLE_Y, CRADLE, BED_Z = 2.0, 1.75, 4.85
#: The door: half of its width, its height and its corners.
DOOR, DOOR_HIGH, DOOR_ROUND = 3.7, 3.95, 1.15


class Kit:
    """The pieces of the MegaKit that have been read already."""

    def __init__(self, root):
        self.root, self.known = root, {}

    def __call__(self, name):
        if name not in self.known:
            self.known[name] = kit(self.root, name)
        return self.known[name]


WEST_WALL = lambda z: translation(-WALL_X, 0, z) @ turn(90)
EAST_WALL = lambda z: translation(WINDOW_X, 0, z) @ turn(-90)
SOUTH_WALL = translation(0, 0, SOUTH) @ turn(180)
NORTH_WALL = translation(0, 0, NORTH)


def _bent(out=0.0, steps=9):
    """The section of the room, from the floor to the west to the floor to the east, and which way its inside is."""
    angles = np.radians(np.linspace(0, 90, steps))
    p, n = [], []
    for side, x in ((-1, WALL_X), (1, WINDOW_X)):
        turns = angles if side < 0 else angles[::-1]
        way = np.stack([side * np.cos(turns), np.sin(turns)], 1)
        p.append(np.array([side * (x - CURVE), CEILING - CURVE]) + way * (CURVE + out))
        n.append(-way)
    foot = lambda side, x: np.array([[side * (x + out), y] for y in (0.0, 1.4, 2.8)])
    p = np.concatenate([foot(-1, WALL_X), *p, foot(1, WINDOW_X)[::-1]])
    n = np.concatenate([np.tile([1.0, 0.0], (3, 1)), *n, np.tile([-1.0, 0.0], (3, 1))])
    return p, n


def _shell():
    """The hoops, and where the walls bend into the ceiling."""
    parts = []
    path, inside = _bent()
    long = np.array([(-0.42, 0.0), (-0.42, 0.16), (-0.30, 0.30), (0.30, 0.30), (0.42, 0.16), (0.42, 0.0)])
    for z in (*HOOPS, NORTH + 0.1, SOUTH - 0.1):
        at = np.c_[path, np.full(len(path), z)]
        in3 = np.c_[inside, np.zeros(len(path))]
        parts += swept([CREAM, CREAM, CREAM, CREAM, CREAM], at, in3, [(d, s) for s, d in long], M)
        if z in HOOPS:
            way = at + in3 * 0.312
            way[[0, -1], 1] = 0.45
            parts.append(line(way, in3, 0.17))
            # Its feet.
            for side, x in ((-1, WALL_X), (1, WINDOW_X)):
                parts += slab(DARK, (side * x - 0.36, 0.0, z - 0.5), (side * x + 0.36, 0.42, z + 0.5), M, 0.1)
    # The bend, that hides the ends of the flat walls behind it.
    for middle in (0, len(path) // 2):
        some = slice(3, len(path) // 2) if middle == 0 else slice(middle, -3)
        p, n = path[some], inside[some]
        far = np.concatenate([[0.0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))])
        for z0, z1 in ((NORTH - 0.2, HOOPS[0]), HOOPS, (HOOPS[1], SOUTH + 0.2)):
            ends = [np.c_[p, np.full(len(p), z)] for z in (z0, z1)]
            i = np.arange(len(p) - 1)
            tris = np.concatenate([np.stack([i, i + 1, i + 1 + len(p)], 1), np.stack([i, i + 1 + len(p), i + len(p)], 1)])
            uv = np.concatenate([np.c_[np.full(len(p), z), far + 0.6] for z in (z0, z1)]) / M
            parts.append(facing(Part(WHITE, np.concatenate(ends), np.tile(np.c_[n, np.zeros(len(p))], (2, 1)), uv, tris)))
    return parts


def _frame(hole, deep, rim=TEAL, wide=0.16):
    """Around a hole in a wall: its sides, and a rim that stands out. deep: how far its bottom is."""
    return moulding([CREAM, CREAM, rim, rim, rim], hole, [(0.0, -deep), (0.0, 0.05), (0.03, 0.09), (wide, 0.09), (wide + 0.05, 0.03), (wide + 0.05, 0.0)], M)


def _skirt(half, screen=False):
    """The foot of a wall: a dark step and a panel painted teal, with its handles."""
    parts = plate(TEAL, rounded(-half, 0.16, half, 0.66, 0.12, 3), 0.0, 0.08, M, 0.03)
    parts += slab(DARK, (-half - 0.2, 0.0, 0.0), (half + 0.2, 0.12, 0.13), M)
    for x in np.arange(-half + 0.35, half - 0.5, 0.95):
        parts += plate(JOINT, rounded(x, 0.36, x + 0.5, 0.44, 0.04, 2), 0.08, 0.09, M, 0.004)
    return parts


def _niche(kind):
    """A stretch of the west wall: a deep shelf with its own lamp."""
    hole, deep = rounded(-1.82, 0.86, 1.82, 3.72, 0.55), 1.9
    parts = [wall(WHITE, -BAY / 2, 0.0, BAY / 2, BEND + 0.1, hole, 0.0, M)] + _frame(hole, deep, HONEY if kind == 1 else TEAL) + _skirt(1.85)
    parts.append(lid(TEAL, np.c_[hole.moved(0.0), np.full(len(hole.p), -deep)], M))
    # Its lamp: a long one behind its upper edge, that shines on the back.
    parts += moulding(DARK, rounded(-1.3, 3.55, 1.3, 3.70, 0.07, 3), [(0.0, -0.25), (0.0, -0.75)][::-1], M)
    parts.append(down(WARM, -1.25, 1.25, 3.545, -0.72, -0.30))
    if kind == 1:
        # Where it is seen how a robot is: a wide screen with two small ones, and a desk under them.
        for x0, x1, y0, y1 in ((-0.95, 0.95, 1.85, 3.0), (-1.62, -1.08, 2.0, 2.85), (1.08, 1.62, 2.0, 2.85)):
            parts += plate(DARK, rounded(x0, y0, x1, y1, 0.09, 3), -1.75, -1.55, M, 0.03)
            parts += plate(SCREEN, rounded(x0 + 0.07, y0 + 0.07, x1 - 0.07, y1 - 0.07, 0.05, 3), -1.56, -1.54, M, 0.004)
        # Lines on it: no words, only the shape of someone.
        parts += _chart(-1.535)
        parts += slab(CREAM, (-1.75, 1.28, -1.8), (1.75, 1.40, -0.55), M, 0.04)
        parts += slab(DARK, (-0.75, 1.40, -1.25), (0.75, 1.45, -0.75), M, 0.02)
        for x in (-1.35, 1.2):
            parts += placed([lathe(TIN, [(0.01, 0.0), (0.12, 0.0), (0.12, 0.05), (0.06, 0.08), (0.06, 0.3), (0.10, 0.34), (0.01, 0.34)], 14, M)],
                            translation(x, 1.40, -1.0) @ _up())
        return parts
    for y in (1.72, 2.66):
        parts += slab(CREAM, (-1.80, y - 0.07, -1.85), (1.80, y, -0.45), M, 0.02)
        parts += slab(HONEY if kind == 0 else TIN, (-1.80, y - 0.075, -0.45), (1.80, y + 0.02, -0.41), M)
    rng = np.random.default_rng(31 + kind)
    for y in (0.87, 1.72, 2.66):
        x = -1.62
        while x < 1.35:
            wide = rng.uniform(0.32, 0.62)
            what, high = rng.integers(0, 4), rng.uniform(0.34, 0.62)
            color = (CREAM, HONEY, TIN, DARK, TEAL)[rng.integers(0, 5)]
            z = rng.uniform(-1.25, -0.95)
            if x + wide > 1.7:
                break
            if what < 2:
                parts += slab(color, (x, y, z - 0.3), (x + wide, y + high, z + 0.25), M, 0.05)
                parts += slab(JOINT, (x - 0.01, y + high * 0.55, z - 0.31), (x + wide + 0.01, y + high * 0.62, z + 0.262), M)
                parts += slab(TIN if color != TIN else DARK, (x + wide * 0.35, y + high * 0.66, z + 0.25), (x + wide * 0.65, y + high * 0.80, z + 0.275), M)
            elif what == 2:
                r = wide / 2 * 0.8
                parts += placed([lathe(color, [(0.01, 0), (r, 0), (r, high * 0.8), (r * 0.85, high * 0.86), (r * 0.4, high * 0.9), (0.01, high * 0.9)], 16, M),
                                 lathe(JOINT, [(r * 1.03, high * 0.3), (r * 1.03, high * 0.4)], 16, M)], translation(x + wide / 2, y, z) @ _up())
            else:
                # Lying down, one next to the other.
                r = 0.085
                for k in range(int(wide / (2 * r))):
                    for row in range(2):
                        parts += placed([lathe((TIN, HONEY)[(k + row) % 2], [(0.01, -0.5), (r, -0.5), (r, 0.22), (r * 0.6, 0.25), (0.01, 0.25)], 10, M)],
                                        translation(x + r + k * 2 * r, y + r + row * 2 * r, z))
            x += wide + rng.uniform(0.06, 0.14)
    return parts


def _chart(z):
    """What the screen shows, drawn with bars of light."""
    parts, rng = [], np.random.default_rng(4)
    dark = "dock_dark"
    for k in range(9):
        high = rng.uniform(0.12, 0.62)
        parts += slab(dark, (-0.80 + k * 0.085, 2.05, z - 0.01), (-0.75 + k * 0.085, 2.05 + high, z + 0.002), M)
    ring = [circle(0.45, 2.42, r, 24) for r in (0.36, 0.22)]
    for one in ring:
        parts += moulding(dark, one, [(-0.012, z), (0.012, z)], M)
    return parts


def _up():
    """What was made along Z stands up."""
    m = np.eye(4)
    m[:3, :3] = [[1, 0, 0], [0, 0, 1], [0, -1, 0]]
    return m


def _west():
    parts = []
    # Seen from the room, x goes to the north.
    for kind, z in ((0, 5.0), (1, 0.0), (2, -5.0)):
        parts += placed(_niche(kind), WEST_WALL(z))
    # An arm that hangs from a rail over the rover, with a lamp in its hand, over where the camera goes.
    parts += slab(DARK, (-8.1, CEILING - 0.26, -6.6), (-7.5, CEILING - 0.02, 6.6), M, 0.05)
    parts += slab(CREAM, (-8.25, CEILING - 0.62, -1.4), (-7.35, CEILING - 0.24, -0.3), M, 0.10)
    joints = [np.array(p) for p in ((-7.8, 5.6, -0.85), (-7.4, 5.0, -2.0), (-6.4, 4.95, -1.1), (-6.45, 4.15, -1.5))]
    for (a, b), r in zip(zip(joints, joints[1:]), (0.17, 0.14, 0.10)):
        parts.append(tube(CREAM, [a, b], r, 12))
        way = (b - a) / np.linalg.norm(b - a)
        parts.append(tube(HONEY, [a + way * 0.30, a + way * 0.42], r + 0.015, 12))
    for at, r in zip(joints[:-1], (0.26, 0.23, 0.19)):
        parts += _ball(at, r, DARK)
    parts += placed([lathe(DARK, [(0.30, -0.12), (0.30, -0.14), (0.34, -0.14), (0.34, -0.10), (0.20, 0.12), (0.01, 0.12)], 20, M),
                     lathe(WARM, [(0.01, -0.12), (0.30, -0.12)], 20, M)], translation(*joints[-1]) @ _up())
    return parts


def _ball(at, radius, material, axis=0):
    """A joint: a short drum with its caps."""
    r = radius
    drum = lathe(material, [(r * 0.45, -r * 0.85), (r * 0.85, -r * 0.85), (r, -r * 0.7), (r, r * 0.7), (r * 0.85, r * 0.85), (r * 0.45, r * 0.85)], 18, M)
    cap = [lathe(TIN, [(0.01, s * r * 0.88), (r * 0.5, s * r * 0.88), (r * 0.5, s * r * 0.8)][::-s], 14, M) for s in (-1, 1)]
    return placed([drum, *cap], translation(*at) @ turn(90 if axis == 0 else 0))


def _east():
    """The windows. There is no glass: the outside is right there."""
    parts = []
    half, sill, top, corner = WINDOW
    hole = rounded(-half, sill, half, top, corner, 8)
    for z in (-BAY, 0.0, BAY):
        bay = [wall(WHITE, -BAY / 2, 0.0, BAY / 2, BEND + 0.1, hole, 0.0, M)]
        bay += moulding([TIN, MINT, CREAM, CREAM, TEAL, TEAL, TEAL], hole, [(0.0, -0.75), (0.0, -0.42), (0.0, -0.39), (0.0, 0.06), (0.04, 0.11), (0.20, 0.11), (0.25, 0.05), (0.25, 0.0)], M)
        parts += placed(bay + _skirt(1.9), EAST_WALL(z))
    # A long rail to lean on.
    for z in (-BAY, 0.0, BAY):
        parts.append(tube(TIN, [(WINDOW_X - 0.22, 0.86, z - 1.9), (WINDOW_X - 0.22, 0.86, z + 1.9)], 0.035, 8))
        for off in (-1.7, 0.0, 1.7):
            parts.append(tube(TIN, [(WINDOW_X, 0.80, z + off), (WINDOW_X - 0.22, 0.86, z + off)], 0.025, 6))
    return parts


def _cradle():
    """Where the robot slept: a round mouth in the wall, padded inside, with a ring of light and two arms that let go."""
    mouth, y = circle(0.0, CRADLE_Y, CRADLE, 64), CRADLE_Y
    deep = 0.95
    parts = [wall(WHITE, -3.3, 0.0, 3.3, CEILING + 0.1, circle(0.0, y, CRADLE, 64), 0.0, M)]
    # Its collar: white, with the light set into its middle.
    parts += moulding([DARK, CREAM, CREAM, DARK, CREAM, CREAM, TEAL, TEAL], mouth,
                      [(-0.16, -0.45), (0.0, -0.20), (0.0, 0.16), (0.06, 0.24), (0.25, 0.24), (0.42, 0.24), (0.50, 0.17), (0.50, 0.07), (0.62, 0.0)], M)
    parts.append(ring_line(mouth, 0.155, 0.252, 0.17))
    # The padding: eight long pieces that lean back to the middle, and as many around them.
    bowl = lambda r: -deep + 0.62 * np.clip(r / (CRADLE - 0.12), 0, 1) ** 2.2
    for k in range(8):
        middle = np.radians(45.0 * k + 22.5)
        for r0, r1, bulge in ((0.46, 1.16, 0.13), (1.19, 1.66, 0.12)):
            def place(u, v, r0=r0, r1=r1):
                r = r0 + (r1 - r0) * u
                spread = np.radians(22.5) - 0.022 / r
                a = middle + (2 * v - 1) * spread
                return np.stack([np.cos(a) * r, y + np.sin(a) * r, bowl(r)], 2)
            parts.append(cushion(HONEY, place, bulge, 8, M))
    under = np.linspace(0, CRADLE, 9)
    parts += placed([lathe(JOINT, [(max(r, 0.01), bowl(r) - 0.015) for r in under[::-1]], 48, M)], translation(0, y, 0))
    # The plug in its middle.
    parts += placed([lathe(DARK, [(0.44, -deep), (0.44, -deep + 0.13), (0.38, -deep + 0.18), (0.27, -deep + 0.18), (0.24, -deep + 0.12)], 32, M),
                     lathe(TIN, [(0.24, -deep + 0.12), (0.17, -deep + 0.12), (0.15, -deep + 0.24), (0.01, -deep + 0.24)], 24, M)], translation(0, y, 0))
    parts += moulding(MINT, circle(0.0, y, 0.325, 32), [(-0.018, -deep + 0.186), (0.018, -deep + 0.186)], M)
    # A hood over it, with a lamp.
    parts += placed(moulding([CREAM, CREAM], rounded(-1.55, 0.0, 1.55, 0.42, 0.2, 5), [(-0.05, 1.25), (0.0, 1.18), (0.0, 0.0)], M, first=CREAM), translation(0, 4.62, 0))
    parts.append(down(WARM, -1.2, 1.2, 4.615, 0.35, 0.95))
    # The two arms that held it, folded against the wall: at the height of the camera, they would push it.
    for side in (-1, 1):
        a, b, c, d = (np.array((side * x, h, z)) for x, h, z in ((2.62, 2.0, 0.05), (2.62, 2.0, 0.42), (3.0, 2.85, 0.42), (2.72, 3.72, 0.40)))
        parts += placed([lathe(DARK, [(0.40, 0.0), (0.40, 0.18), (0.32, 0.26), (0.01, 0.26)], 24, M)], translation(a[0], a[1], 0.0))
        parts.append(tube(TIN, [a, b], 0.15, 12))
        parts += _ball(b, 0.24, CREAM) + _ball(c, 0.19, DARK)
        parts.append(tube(CREAM, [b, c], 0.13, 12))
        parts.append(tube(HONEY, [b + (c - b) * 0.42, b + (c - b) * 0.58], 0.145, 12))
        parts.append(tube(CREAM, [c, d], 0.10, 12))
        # Its hand: a soft plate as wide as a shoulder.
        parts += _ball(d, 0.16, DARK)
        parts += placed([lathe(HONEY, [(0.01, 0.0), (0.24, 0.0), (0.30, 0.05), (0.30, 0.11), (0.24, 0.16), (0.01, 0.16)], 20, M)],
                        translation(*(d + (-side * 0.16, 0.10, 0.0))) @ turn(-side * 90))
    # What feeds it, along the wall.
    for side in (-1, 1):
        for k, material in enumerate((DARK, HONEY, DARK)):
            x = 1.72 + 0.17 * k
            end = CRADLE_Y + np.sqrt(2.28 ** 2 - x ** 2)
            parts.append(tube(material, [(side * (x + 0.45), CEILING, 0.10), (side * (x + 0.45), end + 0.75, 0.10), (side * (x + 0.30), end + 0.36, 0.10),
                                         (side * x, end, 0.10)], 0.06, 8))
    return parts


def _south():
    parts = _cradle()
    # Seen from the room, x goes to the west.
    for side in (-1, 1):
        x0, x1 = (3.3, WALL_X + 0.3) if side > 0 else (-WALL_X - 0.3, -3.3)
        middle = (x0 + x1) / 2
        hole = rounded(middle - 1.9, 1.55, middle + 1.9, 3.45, 0.42)
        parts.append(wall(WHITE, x0, 0.0, x1, CEILING + 0.1, hole, 0.0, M))
        parts += _frame(hole, 0.75)
        parts.append(lid(TEAL, np.c_[hole.moved(0.0), np.full(len(hole.p), -0.75)], M))
        parts.append(down(WARM, middle - 1.4, middle + 1.4, 3.43, -0.62, -0.42))
        parts += placed(_skirt(2.7), translation(middle, 0, 0))
        # Batteries in their sockets, one of them missing.
        for k in range(5):
            x = middle - 1.44 + 0.72 * k
            parts += placed([lathe(DARK, [(0.30, 0.0), (0.30, 0.10), (0.25, 0.10), (0.25, 0.02), (0.01, 0.02)], 20, M)], translation(x, 2.02, -0.74) @ _up())
            if (side, k) == (1, 3):
                continue
            parts += placed([lathe(CREAM, [(0.22, 0.02), (0.22, 0.85), (0.16, 0.95), (0.01, 0.95)], 18, M), lathe(HONEY, [(0.228, 0.24), (0.228, 0.40)], 18, M),
                             lathe(TIN, [(0.10, 0.95), (0.10, 1.03), (0.01, 1.03)], 12, M)], translation(x, 2.02, -0.42) @ _up())
        parts += slab(CREAM, (middle - 1.85, 1.92, -0.74), (middle + 1.85, 2.02, -0.10), M, 0.02)
    return placed(parts, SOUTH_WALL)


def door():
    """The door between the dock and the cargo deck, looking at +Z, and the hole that the wall needs for it."""
    parts = []
    # It goes under the floor, so that its sides do not lie on it.
    hole, deep = rounded(-DOOR, -0.6, DOOR, DOOR_HIGH, (0.0, 0.0, DOOR_ROUND, DOOR_ROUND), 8), 0.8
    parts += moulding([JOINT, CREAM, CREAM, DARK, CREAM, CREAM, TEAL, TEAL], hole,
                      [(0.0, -deep), (0.0, -0.35), (0.0, 0.10), (0.05, 0.16), (0.24, 0.16), (0.40, 0.16), (0.47, 0.10), (0.47, 0.05), (0.56, 0.0)], M)
    ring = hole.moved(0.145)
    ring = ring[ring[:, 1] > 0.0]
    first = np.argmin(ring[:, 0] < 0) if ring[0, 0] < 0 else 0
    ring = np.roll(ring, -first, 0)
    ring = np.concatenate([[[ring[0, 0], 0.02]], ring, [[ring[-1, 0], 0.02]]])
    parts.append(line(np.c_[ring, np.full(len(ring), 0.172)], (0, 0, 1), 0.17))
    # Its two leaves, with a round window in each.
    for side in (-1, 1):
        x0, x1 = (0.03, DOOR) if side > 0 else (-DOOR, -0.03)
        leaf = rounded(x0, 0.0, x1, DOOR_HIGH, (0, 0, DOOR_ROUND, 0) if side > 0 else (0, 0, 0, DOOR_ROUND), 8)
        port = circle(side * 1.75, 2.35, 0.52, 32)
        parts += moulding([TEAL, JOINT], leaf, [(-0.05, -deep + 0.22), (0.0, -deep + 0.16), (0.0, -deep)], M)
        inner = _ring(leaf, -0.05)
        parts.append(_leaf_face(inner, port, -deep + 0.22))
        parts += moulding([DARK, CREAM, CREAM, CREAM], port, [(-0.02, -deep + 0.05), (0.0, -deep + 0.24), (0.03, -deep + 0.29), (0.12, -deep + 0.29), (0.16, -deep + 0.22)], M)
        parts.append(lid(WARM, np.c_[port.moved(0.0), np.full(len(port.p), -deep + 0.06)], M))
        # Its handle, and a band of honey at its foot.
        parts += plate(CREAM, rounded(min(side * 0.22, side * 0.50), 1.55, max(side * 0.22, side * 0.50), 3.0, 0.12, 4),
                       -deep + 0.22, -deep + 0.31, M, 0.03)
        parts += plate(DARK, rounded(min(side * 0.31, side * 0.41), 1.75, max(side * 0.31, side * 0.41), 2.8, 0.05, 3), -deep + 0.31, -deep + 0.32, M, 0.006)
        parts += plate(HONEY, rounded(min(side * 0.14, side * 3.55), 0.30, max(side * 0.14, side * 3.55), 0.62, 0.08, 3), -deep + 0.22, -deep + 0.25, M, 0.02)
        for k in range(5):
            x = 0.42 + 0.62 * k
            stripe = [(x, 0.30), (x + 0.28, 0.30), (x + 0.52, 0.62), (x + 0.24, 0.62)]
            points = np.array([(side * a, b) for a, b in stripe][::side])
            parts.append(lid(DARK, np.c_[points, np.full(4, -deep + 0.262)], M))
    return parts, hole


def _north():
    """The door to the cargo deck, and what is at its sides."""
    parts, hole = door()
    parts.append(wall(WHITE, -5.0, -0.7, 5.0, CEILING + 0.1, hole, 0.0, M))
    # A lamp over it.
    parts += plate(DARK, rounded(-1.7, 4.72, 1.7, 5.05, 0.16, 4), 0.0, 0.10, M, 0.03)
    parts += plate(COVE, rounded(-1.55, 4.81, 1.55, 4.96, 0.07, 4), 0.10, 0.115, M, 0.006)
    for side in (-1, 1):
        x0, x1 = (5.0, WALL_X + 0.3) if side > 0 else (-WALL_X - 0.3, -5.0)
        middle = (x0 + x1) / 2
        parts.append(sheet(WHITE, (x0, 0, 0), (x1 - x0, 0, 0), (0, CEILING + 0.1, 0), M))
        parts += placed(_skirt(1.75), translation(middle, 0, 0))
        parts += plate(TEAL, rounded(middle - 1.5, 1.0, middle + 1.5, 3.6, 0.3, 5), 0.0, 0.08, M, 0.04, CREAM)
        parts += plate(DARK, rounded(middle - 1.05, 1.95, middle + 1.05, 3.2, 0.14, 4), 0.08, 0.13, M, 0.03)
        parts += plate(SCREEN, rounded(middle - 0.95, 2.05, middle + 0.95, 3.1, 0.08, 4), 0.13, 0.14, M, 0.005)
        if side > 0:
            for k in range(14):
                high = 0.10 + 0.62 * abs(np.sin(0.9 * k)) * (0.4 + 0.6 * np.sin(np.pi * k / 13))
                parts += slab(DARK, (middle - 0.82 + 0.12 * k, 2.55 - high / 2, 0.135), (middle - 0.75 + 0.12 * k, 2.55 + high / 2, 0.146), M)
        else:
            for x, radius in ((-0.42, 0.40), (-0.42, 0.25), (0.45, 0.32)):
                parts += moulding(DARK, circle(middle + x, 2.575, radius, 24), [(-0.018, 0.146), (0.018, 0.146)], M)
            for a, b in ((-0.02, 0.0), (0.0, 0.5)):
                parts.append(_hand(middle + 0.45, 2.575, 0.30, a + b))
        for k in range(4):
            parts += placed([lathe((TIN, HONEY, TIN, CREAM)[k], [(0.09, 0.08), (0.09, 0.13), (0.07, 0.15), (0.01, 0.15)], 16, M)], translation(middle - 0.75 + 0.5 * k, 1.45, 0))
    return placed(parts, NORTH_WALL)


def _hand(x, y, long, turned):
    """Of a dial."""
    way, side = np.array([np.sin(turned), np.cos(turned)]), np.array([np.cos(turned), -np.sin(turned)]) * 0.016
    points = np.array([(x, y) + side * -1, (x, y) + side, (x, y) + way * long + side, (x, y) + way * long - side])
    return lid(DARK, np.c_[points, np.full(4, 0.147)], M)


def _ring(outline, out):
    ring = outline.moved(out)
    return ring[np.linalg.norm(ring - np.roll(ring, 1, 0), axis=1) > 1e-6]


def _leaf_face(ring, port, z):
    """The face of a leaf, around its window."""
    middle = port.p.mean(0)
    turned = lambda p: np.arctan2(p[:, 1] - middle[1], p[:, 0] - middle[0])
    angles = np.unique(np.round(np.concatenate([turned(ring), turned(port.p)]), 6))
    rays = np.stack([np.cos(angles), np.sin(angles)], 1)
    a, b = reach(port.p, middle, rays), reach(ring, middle, rays)
    j = np.roll(np.arange(len(angles)), -1)
    quads = np.stack([b, b[j], a[j], a], 1)
    return faces(TEAL, np.concatenate([quads, np.full((len(quads), 4, 1), z)], 2), M)


def _ceiling():
    """Flat, with a great round hollow that has the light around it."""
    parts = []
    hole = rounded(-5.4, -4.9, 5.4, 4.9, 1.9, 9)
    x = WALL_X - CURVE + 0.02
    # Made looking at +Z, and turned to look down.
    flat = [wall(WHITE, -x, NORTH - 0.2, x + 0.2, SOUTH + 0.2, hole, 0.0, M)]
    flat += moulding([CREAM, CREAM, TEAL, TEAL], hole, [(0.0, -0.75), (0.0, 0.04), (0.04, 0.08), (0.22, 0.08), (0.27, 0.0)], M)
    # The light: a ring as wide as a hand, all around, in a step.
    flat += moulding([TEAL, CREAM, COVE, DARK], hole, [(-1.5, -0.70), (-0.85, -0.70), (-0.62, -0.42), (-0.30, -0.42), (0.0, -0.42)], M)
    flat.append(lid(TEAL, np.c_[hole.moved(-1.5), np.full(len(hole.p), -0.70)], M))
    # What it has in the middle: a round vent.
    flat += moulding([DARK, CREAM, CREAM, CREAM], circle(0, 0, 0.95, 40), [(0.0, -0.70), (0.0, -0.50), (0.08, -0.44), (0.30, -0.44), (0.38, -0.70)], M)
    for k in range(5):
        r = 0.82 - 0.17 * k
        flat += moulding([DARK, DARK], circle(0, 0, r, 32), [(-0.05, -0.58 - 0.01 * k), (0.0, -0.52 - 0.01 * k), (0.03, -0.66)], M)
    down = np.eye(4)
    down[:3, :3] = [[1, 0, 0], [0, 0, -1], [0, 1, 0]]
    down[:3, 3] = (0, CEILING, 0)
    parts += placed(flat, down)
    # Pipes along the bend, over the windows and over the door.
    for y, r, material in ((5.55, 0.10, TIN), (5.82, 0.07, HONEY)):
        parts.append(tube(material, [(-7.0, y, NORTH + 0.18), (7.0, y, NORTH + 0.18)], r, 10))
        for px in (-6.2, -3.1, 0.0, 3.1, 6.2):
            parts.append(tube(DARK, [(px - 0.07, y, NORTH + 0.18), (px + 0.07, y, NORTH + 0.18)], r + 0.03, 10))
    return parts


def _ground(material, quads):
    """Flat pieces of the floor, given by their corners (x, z), with the plates of the whole floor."""
    corners3 = [np.c_[q[:, 0], np.zeros(len(q)), q[:, 1]] for q in (np.asarray(q, float) for q in quads)]
    good = []
    for q in corners3:
        normal = np.cross(q[1] - q[0], q[2] - q[0]) + (np.cross(q[2] - q[0], q[3] - q[0]) if len(q) > 3 else 0)
        good.append(q if normal[1] > 0 else q[::-1])
    part = faces(material + FLOOR, good, 1.0)
    part.n[:] = (0, 1, 0)
    part.uv = part.p[:, [0, 2]] / HEX_METRES
    return part


def _floor():
    parts = []
    x, z = WALL_X + 0.3, SOUTH + 0.2
    # A round plate where the robot stands, let into the plates of the rest.
    radius = 2.05
    ring = circle(0.0, BED_Z, radius, 64)
    rest = wall("rest", -x, NORTH - 1.0, x, z, ring, 0.0, 1.0)
    q = rest.p[:, :2].reshape(-1, 4, 2)
    parts.append(_ground(WET, q))
    turned = lambda r: circle(0.0, BED_Z, r, 64).p
    for r0, r1, material in ((2.05, 1.92, "dock_step"), (1.92, 1.50, "dock_pale"), (1.50, 1.42, "dock_step")):
        a, b = turned(r0), turned(r1)
        parts.append(_ground(material, np.stack([a, np.roll(a, -1, 0), np.roll(b, -1, 0), b], 1)))
    parts.append(_ground(WET, [turned(1.42)]))
    up = (0, 1, 0)
    flat = lambda points: np.c_[points[:, 0], np.full(len(points), 0.008), points[:, 1]]
    parts.append(line(flat(turned(1.985)), up, 0.15, closed=True))
    # Two lines from it to the door, and across the door.
    for side in (-1, 1):
        start = BED_Z - np.sqrt(1.985 ** 2 - 1.5 ** 2)
        way = np.array([(side * 1.5, start), (side * 1.5, -1.0), (side * 1.5, -3.2), (side * 2.4, -4.4), (side * 2.4, NORTH + 0.05)])
        parts.append(line(flat(way), up, 0.13))
    return parts


OWN["dock_step"] = ("deck_channel", dict(color=(0.05, 0.07, 0.085), roughness=0.4))
OWN["dock_pale"] = ("paint_white", dict(color=(0.62, 0.68, 0.70), roughness=0.4))


def _cover(props, names):
    """The rover is smaller than it was: the camera sees over it."""
    parts = loose(props, names)
    return placed(parts, scaling(0.76)) if names == ROVER else parts


def compose(_structure, props, kit_root):
    pieces = Kit(kit_root)
    parts = _shell() + _west() + _east() + _south() + _north() + _ceiling() + _floor()
    parts += backing("tile_painted_gun_metal", (-WALL_X - 2.4, -0.3, NORTH - 1.6), (WINDOW_X + 0.2, CEILING + 1.0, SOUTH + 1.6), ("west", "north", "south", "down"))
    parts.append(sheet("tile_painted_gun_metal@backing", (-WALL_X - 2.4, CEILING + 1.0, NORTH - 1.6), (WALL_X + WINDOW_X + 2.6, 0, 0), (0, 0, SOUTH - NORTH + 3.2), 5.0))
    for names, x, y, z, degrees in COVER:
        parts += placed(lighter(_cover(props, names), 0.55 if names == ROVER else 0.25), translation(x, y, z) @ turn(degrees))
    for name, x, y, z, degrees in KIT_COVER:
        parts += placed(standing(pieces(name)), translation(x, y, z) @ turn(degrees))
    return [part for part in parts if len(part.tris)]


def solids(_structure, props, kit_root):
    boxes = [box_around(_cover(props, names), translation(x, y, z) @ turn(degrees)) for names, x, y, z, degrees in COVER]
    return boxes + [box_around(standing(kit(kit_root, name)), translation(x, y, z) @ turn(degrees))
                    for name, x, y, z, degrees in KIT_COVER if name not in FLAT_COVER] + room_boxes((-9.4, 0, -6.9), (9.6, 5.7, 6.7))


def emitters(parts, surfaces):
    lamps = Emitters()
    far = DISC * 160.0
    side = np.cross(DISC, (0, 1, 0))
    lamps.add(window_light(far - side * 9 - np.array([0, 3, 0]), side * 18, (0, 6, 0))[:, ::-1], DISC_LIGHT * 1700.0, 24)
    lamps.add(window_light((WINDOW_X + 0.3, WINDOW[1], NORTH), (0, 0, SOUTH - NORTH), (0, WINDOW[2] - WINDOW[1], 0))[:, ::-1],
              np.array([0.62, 0.80, 1.0]) * 0.6, 32)
    lamps.add(panel((0, CEILING - 0.35, 0), WALL_X * 0.7, SOUTH * 0.7), np.array([1.0, 0.94, 0.84]) * 0.3, 32)
    # Over the cradle, warm: it is where one looks from the first moment.
    lamps.add(wall_light((0, 4.0, SOUTH - 1.6), (0, -0.55, 1), 2.4, 0.5), np.array([1.0, 0.80, 0.52]) * 9.0, 24)
    add_glowing(lamps, parts, surfaces)
    return lamps


def can_walk(x, z):
    """src/levels/dock.gd has the same limits."""
    return (np.abs(x) < 8.0) & (np.abs(z) < 5.6)


def eyes():
    """Places from where the scenes of the story see the room."""
    rng = np.random.default_rng(3)
    return np.array([(rng.uniform(-9, 9), rng.choice([0.6, 1.8, 3.0]), rng.uniform(-6.6, 6.6)) for _ in range(40)])


def edge_limit(points):
    return np.full(len(points), 0.9)


def seen_outside(_eye, directions, distances):
    return sky_light(directions) * (distances > 1e8)[:, None]
