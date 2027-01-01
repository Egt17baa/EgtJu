"""What the houses of the plaza are made of, and what stands before them. What is on a wall has it at z = 0, looks at +Z and has its
middle at x = 0; the rest stands on y = 0. What is "plain" gets its color where it is placed: see TINT in assetlib/kits.py."""
import numpy as np

from .. import shapes as sh
from ..model import again
from ..room_model import Piece, bolts, cube, hose, side, slant, slice_of

#: The pieces of this set, in the order in which they are made.
PIECES = ("window", "upper", "tall", "shutter", "door", "frame", "awning", "lantern", "rail", "unit", "pipe", "box", "bench", "post", "basin", "bowl",
          "bed", "curb", "bin", "gate", "rib", "foot", "vent", "sun", "parasol")
#: Against their wall, from the front; those of the floor above, from below.
_FRONT = ((-9, 1.7, 9), (0, 1.7, 14), (9, 1.7, 9), (-7, 7, 8), (0, 9, 14), (7, 7, 8), (-3, 1.7, 3), (3, 1.7, 3))
_LOW = ((-9, -1.7, 9), (0, -1.7, 14), (9, -1.7, 9), (-7, 2, 8), (0, 4, 14), (7, 2, 8), (-3, -2.5, 3), (3, -2.5, 3))
SEEN = {"window": _FRONT, "upper": _LOW, "tall": _LOW, "shutter": _FRONT, "door": _FRONT, "frame": _FRONT, "lantern": _FRONT, "rail": _LOW, "unit": _LOW,
        "pipe": _FRONT, "box": _FRONT, "gate": _FRONT, "rib": ((-6, 12, -8), (0, 14, -14), (6, 12, 8), (0, 14, 14), (-6, 9, 0), (6, 9, 0)),
        "foot": ((-9, 1.7, 9), (0, 1.7, 12), (9, 1.7, 9), (-3, 4, 9), (3, 4, 9))}
BACK = (again(turn=("y", 180.0)),)
#: How deep a window is in its wall.
DEEP = 0.26


def _casement(m, x1, y1, bars, sill=True):
    """Half of a window, and its image: its surround of stone, the frames that open, the curtain that is drawn to its side and its sill."""
    t, back = 0.075, -DEEP
    m.part("surround", twin=True)
    m.add(cube(x1, x1 + 0.13, 0, y1, back, 0.045, 0.02), "stone")
    m.add(cube(0, x1 + 0.13, y1, y1 + 0.15, back, 0.055, 0.02), "stone")
    m.fine(lambda: cube(0, 0.11, y1 + 0.01, y1 + 0.145, 0, 0.08, 0.02), "stone")
    if sill:
        m.add(cube(0, x1 + 0.17, -0.10, 0, back, 0.15, 0.025), "stone")
    m.part("casement", twin=True)
    m.add(cube(0, x1, 0, t + 0.02, back + 0.05, back + 0.13, 0.015), "white")
    m.add(cube(0, x1, y1 - t, y1, back + 0.05, back + 0.13, 0.015), "white")
    m.add(cube(x1 - t, x1, t, y1 - t, back + 0.05, back + 0.13, 0.015), "white")
    for x in bars:
        m.add(cube(max(x - 0.04, 0), x + 0.04, t, y1 - t, back + 0.05, back + 0.13, 0.015), "white")
    m.add(cube(0, x1 - t, y1 * 0.68 - 0.022, y1 * 0.68 + 0.022, back + 0.06, back + 0.11, 0.01), "white")
    m.part("curtain", twin=True)
    # Gathered: held at its waist, with folds.
    wide, u = min(x1 * 0.42, 0.42), np.linspace(0, 1, 25 if sh.is_fine() else 2)
    fold = 0.022 * np.cos(u * np.pi * 12) * sh.is_fine()
    rows = [np.c_[x1 - 0.02 - u * wide * k, np.full(len(u), y), back + 0.032 + fold] for y, k in ((0.02, 0.82), (y1 * 0.36, 0.50), (y1 * 0.72, 0.86), (y1 - 0.05, 1.0))]
    n = len(u)
    m.add(sh.from_faces(np.concatenate(rows), [(j * n + i + 1, j * n + i, (j + 1) * n + i, (j + 1) * n + i + 1) for j in range(3) for i in range(n - 1)]), "linen")
    m.add(cube(0, x1, y1 - 0.24, y1 - 0.04, back + 0.02, back + 0.045, 0), "linen")
    return m


def window(_only=()):
    """Of the ground floor: 2.10 x 1.50, with its lower edge at y = 0."""
    return _casement(Piece(), 1.05, 1.5, (0.0, 0.52))


def upper(_only=()):
    """Of the floor above: 1.24 x 1.45."""
    return _casement(Piece(), 0.62, 1.45, (0.0,))


def tall(_only=()):
    """The one that opens to a balcony: 1.24 x 2.18."""
    m = _casement(Piece(), 0.62, 2.18, (0.0,), sill=False)
    m.part("panel", twin=True)
    m.add(cube(0.04, 0.55, 0.09, 0.62, -DEEP + 0.06, -DEEP + 0.115, 0.015), "white")
    return m


def shutter(_only=()):
    """Of slats, folded on the wall: 0.50 x 1.50. Plain."""
    m = Piece()
    m.part("leaf", share=1.25)
    if sh.is_fine():
        for x in (-0.25, 0.19):
            m.add(cube(x, x + 0.06, 0, 1.5, 0.01, 0.065, 0.01), "plain")
        for y in (0.0, 0.70, 1.42):
            m.add(cube(-0.19, 0.19, y, y + 0.08, 0.01, 0.065, 0.01), "plain")
        for y in [0.10 + 0.0545 * i for i in range(11)] + [0.80 + 0.0545 * i for i in range(11)]:
            m.add(cube(-0.2, 0.2, y, y + 0.042, 0.026, 0.040, 0.004).turn("x", 32, (0, y + 0.02, 0.033)), "plain")
        m.add(cube(-0.2, 0.2, 0.03, 1.45, 0.005, 0.014, 0), "plain")
        m.add([cube(-0.262, -0.19, y, y + 0.05, 0.05, 0.075, 0.008) for y in (0.16, 1.28)], "gun")
    else:
        m.add(cube(-0.25, 0.25, 0, 1.5, 0.01, 0.065, 0), "plain")
    return m


def door(_only=()):
    """The leaf: 1.70 x 2.70, its back at z = 0. Plain, but for its window and its handle."""
    m = Piece()
    m.part("leaf", share=1.1)
    m.add(cube(-0.85, 0.85, 0.02, 2.7, 0.0, 0.06, 0.01), "plain")
    for x0, x1, y0, y1 in ((-0.66, -0.06, 0.24, 1.0), (0.06, 0.66, 0.24, 1.0), (-0.66, 0.66, 1.14, 1.5)):
        m.add(cube(x0, x1, y0, y1, 0.05, 0.095, 0.03), "plain")
        m.fine(lambda: cube(x0 + 0.07, x1 - 0.07, y0 + 0.07, y1 - 0.07, 0.08, 0.11, 0.02), "plain")
    m.part("bull", share=1.2)
    around = [(0.27, 0.05), (0.36, 0.05), (0.36, 0.10), (0.33, 0.125), (0.29, 0.125), (0.27, 0.10)] if sh.is_fine() else [(0.27, 0.06), (0.36, 0.05), (0.345, 0.12), (0.28, 0.12)]
    m.add(sh.lathe(around, "z", 40 if sh.is_fine() else 14, (0, 2.06, 0)), "brass")
    m.add(sh.drum(0.28, 0.055, 0.075, "z", 32, (0, 2.06, 0)), "glass")
    m.fine(lambda: [cube(-0.015, 0.015, 1.8, 2.32, 0.07, 0.10, 0.008), cube(-0.26, 0.26, 2.045, 2.075, 0.07, 0.10, 0.008)], "brass")
    m.add(cube(0.64, 0.72, 1.02, 1.44, 0.10, 0.155, 0.02), "brass")
    m.fine(lambda: cube(-0.16, 0.16, 1.28, 1.35, 0.09, 0.115, 0.01), "brass")
    m.fine(lambda: cube(-0.84, 0.84, 0.03, 0.17, 0.055, 0.072, 0.005), "brass")
    return m


def frame(_only=()):
    """Around a door, of the station: an opening of 1.70 x 2.70, with its step, the groove where its light goes and a small roof."""
    m = Piece()
    half, high = 0.85, 2.7
    m.part("frame", twin=True)
    line = lambda a, b, z0, z1: slant([(half + a, 0), (half + b, 0), (half + b, high + b - 0.16), (half + b - 0.16, high + b), (0, high + b), (0, high + a),
                                       (half + a, high + a)], z0, z1)
    m.add(line(0.0, 0.30, -0.34, 0.055), "white")
    m.add(line(0.0, 0.14, 0.05, 0.085), "pearl")
    m.add(line(0.21, 0.30, 0.05, 0.085), "pearl")
    m.fine(lambda: cube(half + 0.01, half + 0.13, 0.0, 0.42, 0.08, 0.10, 0.01), "slate")
    m.fine(lambda: bolts([(half + 0.255, y, 0.08) for y in (0.3, 1.0, 1.7, 2.4)], (0, 0, 1), 0.022), "steel")
    m.part("step", twin=True)
    m.add(cube(0, 1.24, 0.0, 0.055, -0.34, 0.36, 0.02), "stone")
    m.part("porch", twin=True)
    m.add(side([(0.0, 3.16), (0.0, 3.26), (0.92, 3.04), (0.92, 2.98)], 0.0, 1.32), "slate")
    m.add(side([(0.88, 2.95), (0.88, 3.07), (0.95, 3.05), (0.95, 2.93)], 0.0, 1.36), "white")
    m.add(sh.tube([(1.16, 2.72, 0.02), (1.16, 2.96, 0.72)], 0.022, 8), "gun")
    m.fine(lambda: [side([(0.02, 3.25), (0.02, 3.29), (0.88, 3.085), (0.88, 3.045)], x, x + 0.035) for x in (0.38, 0.84)], "gun")
    return m


def awning(_only=()):
    """A strip of cloth, 0.36 wide, that falls 0.50 and comes out 1.10, with its round hem. Its top is at the origin. Plain."""
    m = Piece()
    m.part("strip")
    count = 12 if sh.is_fine() else 3
    t = np.linspace(0, 1, count + 1)
    rows, n = np.concatenate([np.c_[np.full(len(t), x), -0.50 * t ** 1.25, 0.02 + 1.08 * t] for x in (-0.18, 0.18)]), len(t)
    top = [(i, i + 1, n + i + 1, n + i) for i in range(count)]
    m.add(sh.from_faces(rows, top), "plain")
    m.add(sh.from_faces(rows - [0, 0.012, 0], [face[::-1] for face in top]), "plain")
    a = np.linspace(0, np.pi, 10 if sh.is_fine() else 4)
    hem = np.r_[[(0.18, -0.50), (-0.18, -0.50)], np.c_[-np.cos(a) * 0.18, -0.58 - np.sin(a) * 0.13]]
    points, round_ = np.c_[hem, np.full(len(hem), 1.10)], tuple(range(len(hem)))
    m.add(sh.from_faces(points, [round_]), "plain")
    m.add(sh.from_faces(points - [0, 0, 0.012], [round_[::-1]]), "plain")
    return m


def lantern(_only=()):
    """Beside a door, on its bracket, without its light. Its foot is at the origin."""
    m = Piece()
    m.part("arm")
    m.add(cube(-0.05, 0.05, -0.10, 0.14, 0, 0.03, 0.01), "gun")
    m.add(hose([(0, 0.0, 0.02), (0, 0.06, 0.13), (0, 0.17, 0.20), (0, 0.20, 0.24)], 0.014, 8, 6) if sh.is_fine() else cube(-0.012, 0.012, 0.0, 0.22, 0.12, 0.15, 0), "gun")
    m.add(sh.lathe([(0.0, 0.22), (0.03, 0.21), (0.13, 0.10), (0.13, 0.08), (0.0, 0.08)], "y", 20, (0, 0, 0.25)), "gun")
    m.add(sh.lathe([(0.0, -0.18), (0.07, -0.18), (0.085, -0.14), (0.0, -0.14)], "y", 16, (0, 0, 0.25)), "gun")
    return m


def rail(_only=()):
    """Of a balcony, 1.00 long: bars, with a long pot for flowers that hangs from it. It stands at z = 0."""
    m = Piece()
    m.part("rail", share=0.9)
    m.add(cube(-0.5, 0.5, 0.98, 1.04, -0.03, 0.03, 0.015), "gun")
    m.add(cube(-0.5, 0.5, 0.08, 0.115, -0.015, 0.015, 0.005), "gun")
    for x in np.arange(-0.4375, 0.45, 0.125):
        m.add(cube(x - 0.009, x + 0.009, 0.1, 0.98, -0.009, 0.009, 0), "gun")
    m.part("trough", share=0.9)
    m.add(side([(0.03, 0.62), (0.03, 0.90), (0.27, 0.90), (0.23, 0.62)], -0.46, 0.46), "clay")
    m.fine(lambda: cube(-0.47, 0.47, 0.85, 0.915, 0.02, 0.285, 0.01), "clay")
    return m


def unit(_only=()):
    """What cools a house: 0.95 x 0.62 x 0.36, on its two arms."""
    m = Piece()
    m.part("case")
    m.add(cube(-0.475, 0.475, 0, 0.62, 0.03, 0.36, 0.035), "white")
    m.add(sh.lathe([(0.20, 0.35), (0.255, 0.35), (0.255, 0.385), (0.20, 0.385)], "z", 32, (-0.15, 0.31, 0)), "pearl")
    m.add(sh.drum(0.205, 0.33, 0.362, "z", 32, (-0.15, 0.31, 0)), "ink")
    m.fine(lambda: [cube(-0.19, 0.19, -0.022, 0.022, 0.362, 0.372, 0.004).turn("z", 60 * i).move(-0.15, 0.31, 0) for i in range(3)], "gun")
    m.fine(lambda: [sh.ring(r, 0.006, "z", (-0.15, 0.31, 0.383), 40, 6) for r in (0.07, 0.125, 0.18)], "steel")
    m.fine(lambda: [cube(0.18, 0.42, y, y + 0.022, 0.355, 0.368, 0.004) for y in np.arange(0.12, 0.5, 0.05)], "slate")
    m.add([cube(x, x + 0.05, -0.08, 0.01, 0, 0.34, 0.01) for x in (-0.38, 0.33)], "gun")
    return m


def pipe(_only=()):
    """What takes the water of a roof down: 3.00 high, with what holds it."""
    m = Piece()
    m.part("pipe", share=0.8)
    m.add(sh.tube([(0, 0.0, 0.09), (0, 3.0, 0.09)], 0.055, 12), "pearl")
    for y in (0.35, 1.75):
        m.add(cube(-0.08, 0.08, y, y + 0.06, 0, 0.155, 0.02), "gun")
    return m


def box(_only=()):
    """For letters: 0.34 x 0.47 x 0.19. Plain."""
    m = Piece()
    m.part("box")
    m.add(cube(-0.17, 0.17, 0, 0.38, 0, 0.15, 0.02), "plain")
    m.add(side([(0, 0.38), (0.0, 0.47), (0.19, 0.40), (0.19, 0.37)], -0.19, 0.19), "plain")
    m.fine(lambda: cube(-0.11, 0.11, 0.27, 0.295, 0.14, 0.155, 0.003), "ink")
    m.fine(lambda: cube(-0.11, 0.11, 0.06, 0.20, 0.145, 0.157, 0.006), "cream")
    return m


def bench(_only=()):
    """1.75 long: three slats to sit on and two behind, on two feet of iron. It looks at +Z."""
    m = Piece()
    m.part("slats", twin=True, share=1.1)
    for z in (-0.06, 0.10, 0.26):
        m.add(cube(0, 0.875, 0.42, 0.465, z, z + 0.14, 0.015), "timber")
    for y, z in ((0.60, -0.14), (0.78, -0.18)):
        m.add(cube(0, 0.875, y, y + 0.14, z, z + 0.04, 0.012).turn("x", -10, (0, y, z)), "timber")
    m.part("foot", twin=True)
    m.add(side([(-0.16, 0.0), (-0.09, 0.0), (-0.02, 0.36), (0.30, 0.36), (0.36, 0.0), (0.43, 0.0), (0.38, 0.42), (-0.06, 0.42), (-0.17, 0.93), (-0.22, 0.93), (-0.11, 0.38)], 0.62, 0.68), "gun")
    m.add(side([(-0.14, 0.64), (0.34, 0.64), (0.36, 0.60), (-0.13, 0.60)], 0.61, 0.69), "timber")
    m.add(cube(0.625, 0.675, 0.42, 0.61, 0.28, 0.33, 0.01), "gun")
    return m


def post(_only=()):
    """A lamp of the garden, 2.34 high, without its light."""
    m = Piece()
    m.part("post")
    if sh.is_fine():
        m.add(sh.lathe([(0, 0), (0.15, 0), (0.15, 0.06), (0.11, 0.10), (0.075, 0.28), (0.085, 0.32), (0.045, 0.38), (0.036, 1.60), (0.06, 1.64), (0.036, 1.68), (0.036, 1.78), (0.10, 1.84), (0, 1.84)], "y", 16), "pine")
        m.add(sh.lathe([(0.03, 0.94), (0.062, 0.94), (0.062, 1.0), (0.03, 1.0)], "y", 16), "brass")
        m.add(sh.lathe([(0, 2.34), (0.025, 2.33), (0.03, 2.27), (0.17, 2.18), (0.19, 2.14), (0, 2.14)], "y", 16), "pine")
    else:
        turned = lambda *rows: sh.from_faces(*sh._skin(np.array([[(np.sin(a) * r, y, np.cos(a) * r) for a in np.arange(8) * np.pi / 4] for r, y in rows])))
        m.add(turned((0.15, 0), (0.15, 0.06), (0.08, 0.32), (0.042, 0.40), (0.036, 1.78), (0.10, 1.84)), "pine")
        m.add(turned((0.19, 2.14), (0.17, 2.18), (0.02, 2.33)), "pine")
    return m


def basin(_only=()):
    """Of the fountain: 1.75 of radius and 0.48 high, with a seat around and tiles on its wall. Without its water."""
    m = Piece()
    m.part("wall", copies=tuple(again(turn=("y", 45.0 * k)) for k in range(1, 8)), share=1.1)
    for profile, coat in (([(1.50, 0.0), (1.66, 0.0), (1.66, 0.40), (1.50, 0.40)], "teal"), ([(1.64, 0.0), (1.72, 0.0), (1.72, 0.10), (1.64, 0.13)], "stone"),
                          ([(1.44, 0.36), (1.46, 0.48), (1.72, 0.48), (1.77, 0.455), (1.77, 0.41), (1.72, 0.38), (1.48, 0.34)], "stone")):
        m.add(slice_of(sh.lathe(profile, "y", 80 if sh.is_fine() else 48), 45), coat)
    if sh.is_fine():
        for i in range(8):
            for j in range(2):
                y = 0.14 + j * 0.125
                coat = ("azure", "white", "teal", "azure")[(i + 2 * j) % 4]
                m.add(cube(-0.075, 0.075, y, y + 0.108, 1.655, 1.68, 0.008).turn("y", 45 * (i + 0.5) / 8), coat)
    m.part("floor")
    m.add(sh.drum(1.52, 0.02, 0.05, "y", 32), "teal")
    return m


def bowl(_only=()):
    """What stands in the middle of the fountain: two bowls, one over the other, and its spout. 2.00 high, without its water."""
    m = Piece()
    m.part("foot", share=1.1)
    m.add(sh.lathe([(0, 0), (0.34, 0), (0.34, 0.12), (0.24, 0.20), (0.17, 0.30), (0.15, 0.62), (0.20, 0.80), (0, 0.80)], "y", 24), "stone")
    m.fine(lambda: sh.ring(0.165, 0.03, "y", (0, 0.46, 0)), "brass")
    m.part("large", share=1.2)
    m.add(sh.lathe([(0, 0.78), (0.24, 0.80), (0.62, 0.95), (0.86, 1.10), (0.90, 1.15), (0.90, 1.19), (0.83, 1.19), (0.60, 1.06), (0, 1.02)], "y", 32), "stone")
    if sh.is_fine():
        m.add([sh.ball(0.055, (np.sin(a) * 0.80, 1.03, np.cos(a) * 0.80)) for a in np.arange(16) * np.pi / 8], "stone")
    m.part("small")
    m.add(sh.lathe([(0, 1.0), (0.13, 1.0), (0.09, 1.12), (0.075, 1.45), (0.16, 1.55), (0.34, 1.66), (0.42, 1.75), (0.42, 1.79), (0.37, 1.79), (0.24, 1.70), (0, 1.68)], "y", 24), "stone")
    m.add(sh.lathe([(0, 1.66), (0.06, 1.66), (0.05, 1.86), (0.075, 1.93), (0.04, 2.0), (0, 2.0)], "y", 12), "brass")
    return m


def bed(_only=()):
    """Where flowers grow: 3.40 x 0.46 x 1.40, of stone, with its corners and a board on its edge. Without its earth."""
    m = Piece()
    half, deep, high = 1.7, 0.7, 0.46
    m.part("side", twin=True, copies=BACK)
    m.add(side([(deep - 0.15, 0), (deep - 0.03, 0), (deep - 0.03, 0.08), (deep - 0.06, 0.10), (deep - 0.06, high - 0.07), (deep - 0.15, high - 0.07)], 0, half - 0.20), "stone")
    m.fine(lambda: [cube(a + 0.01, b - 0.01, c + 0.006, d - 0.006, deep - 0.082, deep - 0.05, 0.014)
                    for c, d, cuts in ((0.11, 0.385, (0, 0.52, 1.05, 1.58)),) for a, b in zip(cuts, cuts[1:])], "stone")
    m.add(cube(0, half - 0.20, high - 0.07, high, deep - 0.20, deep + 0.02, 0.018), "timber")
    m.part("end", twin=True, copies=BACK)
    m.add(cube(half - 0.15, half - 0.06, 0, high - 0.07, 0, deep - 0.1, 0.01), "stone")
    m.add(cube(half - 0.20, half + 0.02, high - 0.07, high, 0, deep - 0.20, 0.018), "timber")
    m.add(cube(half - 0.20, half, 0, high + 0.03, deep - 0.20, deep, 0.025), "stone")
    return m


def curb(_only=()):
    """A box for a tree, 2.60 on each side and 0.56 high, with its seat of wood around. Each wall ends against the next one."""
    m = Piece()
    half, out = 1.3, 1.25
    m.part("side", copies=tuple(again(turn=("y", 90.0 * k)) for k in range(1, 4)))
    if sh.is_fine():
        # Nothing of it is where the ends of the others are, or its end would be in their shadow.
        m.add(cube(-out + 0.03, out - 0.2, 0.01, 0.50, out - 0.19, out - 0.02, 0), "stone")
        m.add(cube(-out, out - 0.2, 0, 0.11, out - 0.2, out, 0.012), "stone")
        m.add([cube(a + 0.008, b - 0.008, 0.125, 0.51, out - 0.2, out, 0.016) for a, b in ((-out - 0.008, -0.42), (-0.42, 0.42), (0.42, out - 0.19))], "stone")
        for z, end in ((half - 0.32, half - 0.15), (half - 0.13, half + 0.04)):
            m.add(sh.prism([(z, -z), (z, z), (end, end), (end, -end)], 0.505, 0.56, "y"), "timber")
        m.add(sh.prism([(half - 0.32, -half + 0.32), (half - 0.32, half - 0.32), (half + 0.03, half + 0.03), (half + 0.03, -half - 0.03)], 0.505, 0.545, "y"), "timber")
    else:
        m.add(cube(-out, out - 0.2, 0, 0.51, out - 0.2, out, 0), "stone")
        m.add(sh.prism([(half - 0.32, -half + 0.32), (half - 0.32, half - 0.32), (half + 0.04, half + 0.04), (half + 0.04, -half - 0.04)], 0.505, 0.56, "y"), "timber")
    return m


def bin(_only=()):
    """A barrel where water is kept, with its tap: 0.62 x 0.92."""
    m = Piece()
    m.part("barrel", share=0.9)
    m.add(sh.lathe([(0, 0), (0.25, 0), (0.31, 0.30), (0.31, 0.62), (0.26, 0.92), (0.22, 0.92), (0.22, 0.86), (0, 0.86)], "y", 20), "timber")
    for y, r in ((0.14, 0.288), (0.44, 0.322), (0.76, 0.300)):
        m.fine(lambda: sh.lathe([(r - 0.04, y), (r, y), (r, y + 0.06), (r - 0.04, y + 0.06)], "y", 40), "gun")
    m.add(sh.tube([(0, 0.24, 0.28), (0, 0.24, 0.40)], 0.022, 8), "brass")
    return m


def gate(_only=()):
    """One of the two leaves of the door of the south: 2.42 x 3.62, from x = 0. Plain panels on a frame of the station."""
    m = Piece()
    m.part("leaf", share=0.9)
    m.add(slant([(0.02, 0), (2.42, 0), (2.42, 2.92), (1.72, 3.62), (0.02, 3.62)], 0.0, 0.05), "plain")
    for y0, y1 in ((0.16, 1.10), (1.24, 2.18)):
        m.add(cube(0.16, 2.26, y0, y1, 0.04, 0.11, 0.03), "plain")
        m.fine(lambda: [cube(x, x + 0.10, y0 + 0.10, y1 - 0.10, 0.10, 0.125, 0.02) for x in np.arange(0.30, 2.1, 0.2)], "plain")
    m.add(slant([(0.16, 2.32), (2.26, 2.32), (2.26, 2.86), (1.66, 3.46), (0.16, 3.46)], 0.04, 0.11), "plain")
    m.fine(lambda: slant([(0.34, 2.46), (2.10, 2.46), (2.10, 2.80), (1.58, 3.32), (0.34, 3.32)], 0.10, 0.125), "glass")
    m.add(cube(0.0, 0.10, 0.0, 3.6, 0.03, 0.14, 0.02), "gun")
    m.add(cube(0.20, 0.27, 0.90, 1.50, 0.11, 0.18, 0.02), "brass")
    m.fine(lambda: bolts([(x, y, 0.045) for y in (0.08, 1.17, 2.25) for x in np.arange(0.3, 2.3, 0.35)], (0, 0, 1), 0.028), "steel")
    return m


def rib(_only=()):
    """A stretch of the arches of the vault, 2.00 long in x: y goes inwards, from 0 to 0.70, and z is its width, 0.84.
    Its rough shape has no step: the light is baked in its corners, and one in a nook darkens the whole face."""
    m = Piece()
    m.part("web", copies=BACK, share=0.9)
    if sh.is_fine():
        hole = lambda x: sh.prism([(x - 0.30, 0.17), (x + 0.30, 0.17), (x + 0.20, 0.46), (x - 0.20, 0.46)], 0.34, 1.0, "z", 0.07)
        m.add(cube(-1, 1, 0.0, 0.10, 0, 0.42, 0.01), "white")
        m.add(side([(0.0, 0.53), (0.42, 0.53), (0.42, 0.60), (0.25, 0.70), (0.07, 0.70), (0.07, 0.68), (0.0, 0.68)], -1, 1), "white")
        m.add(cube(-1, 1, 0.08, 0.56, 0.0, 0.395, 0) - hole(-0.5) - hole(0.5), "white")
        # What is behind its holes is as light as the rest: they are relief, and frame every view.
        m.add(cube(-1, 1, 0.1, 0.55, 0, 0.36, 0), "white")
        m.add([cube(x - 0.10, x + 0.10, 0.10, 0.54, 0.38, 0.41, 0.01) for x in (-1.0, 0.0, 1.0)], "white")
        m.add(bolts([(x + dx, y, 0.408) for x in (-1.0, 0.0, 1.0) for dx in (-0.05, 0.05) for y in (0.18, 0.32, 0.46)], (0, 0, 1), 0.018), "steel")
    else:
        m.add(side([(0.0, 0.0), (0.42, 0.0), (0.42, 0.60), (0.25, 0.70), (0.07, 0.70), (0.07, 0.68), (0.0, 0.68)], -1, 1), "white")
    return m


def foot(_only=()):
    """Where an arch stands, against the line of the houses: 1.32 x 1.30 x 0.80."""
    m = Piece()
    m.part("foot", twin=True)
    m.add(slant([(0, 0), (0.60, 0), (0.60, 0.55), (0.48, 1.30), (0, 1.30)], -0.3, 0.42), "pine")
    m.add(cube(0, 0.66, 0, 0.16, -0.3, 0.5, 0.03), "slate")
    m.add(slant([(0, 0.34), (0.36, 0.34), (0.29, 1.12), (0, 1.12)], 0.40, 0.47), "white")
    m.fine(lambda: bolts([(0.46, 0.34, 0.42), (0.40, 1.16, 0.42), (0.52, 0.08, 0.5)], (0, 0, 1), 0.035), "steel")
    m.fine(lambda: cube(0, 0.2, 0.86, 0.92, 0.46, 0.48, 0.01), "teal")
    return m


def vent(_only=()):
    """On a roof: what lets its air out, under its hat. 0.60 x 1.10."""
    m = Piece()
    m.part("vent", share=0.8)
    m.add(sh.lathe([(0, 0), (0.26, 0), (0.18, 0.10), (0.17, 0.62), (0, 0.62)], "y", 14), "pearl")
    m.add(sh.lathe([(0, 0.66), (0.28, 0.66), (0.30, 0.94), (0.16, 1.06), (0, 1.10)], "y", 14), "white")
    m.fine(lambda: [cube(-0.05, 0.05, 0.69, 0.91, 0.27, 0.31, 0.01).turn("y", 30 * i) for i in range(12)], "slate")
    return m


def sun(_only=()):
    """On a roof too: a panel that looks at the sky, 1.00 x 0.87 x 1.00. It looks at +Z."""
    m = Piece()
    m.part("panel", share=0.8)
    tilt = lambda solid: solid.turn("x", -48).move(0, 0.46, 0.0)
    m.add(tilt(cube(-0.48, 0.48, -0.60, 0.60, -0.025, 0.025, 0.01)), "pearl")
    m.fine(lambda: [tilt(cube(-0.44 + i * 0.22, -0.235 + i * 0.22, -0.56 + j * 0.28, -0.295 + j * 0.28, 0.02, 0.032, 0.004)) for i in range(4) for j in range(4)], "navy")
    m.add([cube(x, x + 0.05, 0, 0.78, -0.38, -0.33, 0.01) for x in (-0.42, 0.37)], "gun")
    return m


def parasol(_only=()):
    """Cloth over a pole: 2.40 x 2.60. Half of its strips are plain, and the others white."""
    m = Piece()
    m.part("cloth", copies=tuple(again(turn=("y", 90.0 * k)) for k in range(1, 4)), share=0.9)
    ring = [(np.sin(a) * 1.2, 2.06, np.cos(a) * 1.2) for a in np.arange(3) * np.pi / 4]
    for k, coat in enumerate(("plain", "white")):
        a, b, top = ring[k], ring[k + 1], (0, 2.56, 0)
        m.add(sh.from_faces([top, a, b], [(0, 1, 2)]), coat)
        m.add(sh.from_faces([(0, 2.55, 0), np.subtract(a, (0, 0.01, 0)), np.subtract(b, (0, 0.01, 0))], [(0, 2, 1)]), coat)
        m.add(sh.from_faces([a, b, np.subtract(b, (0, 0.13, 0)), np.subtract(a, (0, 0.13, 0))], [(0, 3, 2, 1)]), coat)
    m.part("pole")
    m.add(sh.tube([(0, 0.05, 0), (0, 2.62, 0)], 0.028, 8), "timber")
    m.add(sh.lathe([(0, 0), (0.28, 0), (0.28, 0.06), (0.07, 0.12), (0, 0.12)], "y", 14), "stone")
    return m
