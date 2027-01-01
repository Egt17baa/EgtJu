"""The cabin with a window, which is the one of the capsule and the one of the ship: 8.00 x 4.00 and 3.00 high. Its walls are modelled
against z = 0, looking at +Z, with their middle at x = 0; its floor and its ceiling around the origin."""
import numpy as np

from .. import shapes as sh
from ..model import again
from ..room_model import Piece, bolts, cube, hose, pane, side, slant

PIECES = ("padded", "lockers", "aft", "window", "floor", "ceiling", "console", "chest")
_IN = ((-3, 1.6, 3), (0, 1.6, 3.5), (3, 1.6, 3), (0, 2.6, 3), (0, 0.6, 3))
SEEN = {name: _IN for name in ("padded", "lockers", "aft", "window")}


def _frame(m):
    """What all the walls have: their foot, a beam over them that bends into the ceiling, and half a pillar at each end."""
    m.part("frame", twin=True)
    m.add(cube(0, 2.0, 0, 0.22, 0, 0.16, 0.03), "slate")
    m.add(side([(0, 2.52), (0.16, 2.52), (0.62, 2.98), (0.62, 3.05), (0, 3.05)], 0, 2.0), "cream")
    m.add(slant([(1.80, 0.2), (2.0, 0.2), (2.0, 2.6), (1.80, 2.6)], 0, 0.20), "wall")
    m.fine(lambda: cube(1.86, 1.94, 0.4, 2.4, 0.19, 0.225, 0.01), "amber")
    m.fine(lambda: bolts([(1.90, y, 0.2) for y in (0.3, 2.5)], (0, 0, 1), 0.02), "steel")
    m.glow(cube(0, 1.78, 2.44, 2.50, 0.02, 0.13, 0), 1)


def padded(_only=()):
    """A wall with cushions, for when there is no up: 4.00 x 3.00."""
    m = Piece()
    _frame(m)
    m.part("wall")
    m.add(cube(-1.8, 1.8, 0.2, 2.45, -0.05, 0.03, 0), "navy")
    if sh.is_fine():
        for k, x in enumerate((-1.34, -0.447, 0.447, 1.34)):
            for y0, y1 in ((0.98, 1.66), (1.70, 2.38)):
                m.add(cube(x - 0.425, x + 0.425, y0, y1, 0.0, 0.13, 0.055), "linen")
                m.add(sh.drum(0.028, 0.115, 0.14, "z", 14, (x, (y0 + y1) / 2, 0)), "amber")
        m.add([cube(x - 0.425, x + 0.425, 0.28, 0.92, 0.0, 0.10, 0.02) for x in (-1.34, -0.447, 0.447, 1.34)], "pearl")
        m.add([cube(-1.34 + 0.893 * 2 - 0.3, -1.34 + 0.893 * 2 + 0.3, y, y + 0.03, 0.09, 0.115, 0.005) for y in (0.4, 0.5, 0.6, 0.7)], "slate")
    else:
        m.add(cube(-1.78, 1.78, 0.26, 2.40, 0.0, 0.115, 0), "linen")
    m.part("grip")
    m.add(sh.tube([(-0.55, 0.94, 0.11), (-0.55, 0.94, 0.20), (0.55, 0.94, 0.20), (0.55, 0.94, 0.11)], 0.018, 8), "amber")
    return m


def lockers(_only=()):
    """A wall of doors, nets and a small screen: 4.00 x 3.00."""
    m = Piece()
    _frame(m)
    m.part("wall")
    m.add(cube(-1.8, 1.8, 0.2, 2.45, -0.05, 0.03, 0), "navy")
    if sh.is_fine():
        for x0, x1, y0, y1, coat in ((-1.76, -0.90, 0.28, 1.30, "wall"), (-1.76, -0.90, 1.34, 2.38, "wall"), (-0.86, 0.0, 0.28, 0.95, "pearl"), (0.04, 0.90, 0.28, 0.95, "pearl"),
                                     (-0.86, 0.90, 1.80, 2.38, "cream"), (0.94, 1.76, 0.28, 2.38, "wall")):
            m.add(cube(x0, x1, y0, y1, 0.0, 0.14, 0.025), coat)
            m.add(cube(x1 - 0.14, x1 - 0.10, (y0 + y1) / 2 - 0.10, (y0 + y1) / 2 + 0.10, 0.13, 0.175, 0.01), "amber")
            m.add([cube(x0 + 0.08, x0 + 0.34, y1 - 0.10 - 0.05 * k, y1 - 0.08 - 0.05 * k, 0.135, 0.15, 0) for k in range(3)], "slate")
        m.add(cube(-0.84, 0.88, 1.0, 1.76, 0.0, 0.05, 0.01), "slate")
    else:
        m.add(cube(-1.78, 1.78, 0.26, 2.40, 0.0, 0.13, 0), "wall")
    m.part("desk")
    m.add(cube(-0.80, 0.84, 1.0, 1.06, 0.1, 0.42, 0.02), "pearl")
    m.add(cube(-0.60, 0.30, 1.14, 1.70, 0.10, 0.19, 0.03), "ink")
    m.glow(pane(-0.54, 0.24, 1.19, 1.65, 0.20), 4)
    m.part("bottle")
    m.add(sh.lathe([(0, 1.06), (0.06, 1.06), (0.065, 1.28), (0.035, 1.36), (0.035, 1.41), (0, 1.41)], "y", 12, (0.58, 0, 0.27)), "teal")
    return m


def aft(_only=()):
    """The one behind, with its round hatch: 4.00 x 3.00."""
    m = Piece()
    _frame(m)
    m.part("wall")
    m.add(cube(-1.8, 1.8, 0.2, 2.45, -0.05, 0.05, 0), "wall")
    m.fine(lambda: [cube(s * 1.52 - 0.22, s * 1.52 + 0.22, y, y + 0.68, 0.03, 0.11, 0.03) for s in (-1, 1) for y in (0.28, 1.0, 1.72)], "pearl")
    m.part("hatch", share=1.2)
    m.add(sh.lathe([(0.96, 0.0), (1.20, 0.0), (1.20, 0.10), (1.14, 0.17), (1.00, 0.17), (0.96, 0.12)], "z", 32, (0, 1.32, 0)), "slate")
    m.add(sh.lathe([(0, 0.02), (0.97, 0.02), (0.97, 0.07), (0.80, 0.13), (0, 0.15)], "z", 32, (0, 1.32, 0)), "cream")
    m.fine(lambda: [cube(-0.62, 0.62, 1.30 + y, 1.34 + y, 0.13, 0.17, 0.01).turn("z", 0) for y in (-0.5, 0.5)], "navy")
    m.fine(lambda: bolts([(np.cos(a) * 1.08, 1.32 + np.sin(a) * 1.08, 0.17) for a in np.arange(16) * np.pi / 8], (0, 0, 1), 0.026), "steel")
    m.add(sh.ring(0.30, 0.024, "z", (0, 1.32, 0.25), around=28, sides=8), "amber")
    m.add([cube(-0.29, 0.29, 1.30, 1.34, 0.23, 0.265, 0), cube(-0.02, 0.02, 1.03, 1.61, 0.23, 0.265, 0), cube(-0.05, 0.05, 1.27, 1.37, 0.12, 0.25, 0)], "amber")
    return m


def window(_only=()):
    """The one that is almost a whole wall: an opening of 3.20 x 1.94, over a sill, with its two thin uprights."""
    m = Piece()
    m.part("frame", twin=True)
    grown = lambda d: [(0, 0.62 - d), (1.28 + d * 0.41, 0.62 - d), (1.60 + d, 0.94 - d * 0.41), (1.60 + d, 2.24 + d * 0.41), (1.28 + d * 0.41, 2.56 + d), (0, 2.56 + d)]
    border = lambda a, b: grown(b) + grown(a)[::-1]
    m.add(slant(border(0.0, 0.16), -0.25, 0.20), "cream")
    m.fine(lambda: slant(border(0.0, 0.05), 0.15, 0.235), "amber")
    m.fine(lambda: bolts([(1.70, y, 0.2) for y in (1.1, 1.6, 2.1)] + [(x, 2.64, 0.2) for x in (0.3, 0.9)], (0, 0, 1), 0.018), "steel")
    m.add(slant([(0, 0), (2.0, 0), (2.0, 3.05), (0, 3.05), (0, 2.70)] + grown(0.14)[::-1][1:-1] + [(0, 0.48)], -0.1, 0.06), "wall")
    m.add(cube(0.50, 0.56, 0.62, 2.56, -0.16, -0.06, 0.01), "pearl")
    m.part("sill", twin=True)
    m.add(side([(0, 0.24), (0.40, 0.24), (0.52, 0.36), (0.48, 0.46), (0, 0.52)], 0, 1.95), "navy")
    m.fine(lambda: [cube(x, x + 0.16, 0.475, 0.50, 0.20, 0.30, 0.008) for x in (0.2, 0.5, 0.8)], "pearl")
    m.glow(cube(0.05, 1.7, 0.18, 0.22, 0.05, 0.30, 0), 4)
    return m


def floor(_only=()):
    """4.00 x 4.00, its upper side at y = 0."""
    m = Piece()
    m.part("floor", twin=True, copies=(again(turn=("y", 180.0)),))
    if sh.is_fine():
        m.add(cube(0, 2, -0.2, -0.03, 0, 2, 0), "ink")
        m.add(cube(0.0, 0.60, -0.1, 0.0, 0.0, 1.98, 0.01), "deck")
        m.add([cube(0.0, 0.52, -0.02, 0.006, z, z + 0.035, 0.004) for z in np.arange(0.1, 1.95, 0.14)], "slate")
        m.add([cube(0.66, 1.98, -0.1, 0.0, a + 0.02, b - 0.02, 0.012) for a, b in ((0, 1.0), (1.0, 2.0))], "pearl")
        m.add([cube(0.60, 0.66, -0.1, -0.008, 0, 2, 0)], "amber")
        m.add(bolts([(x, 0.0, z) for x in (0.76, 1.88) for z in (0.12, 0.88, 1.12, 1.88)], (0, 1, 0), 0.022), "steel")
    else:
        m.add(cube(0, 2, -0.2, 0.0, 0, 2, 0), "pearl")
    return m


def ceiling(_only=()):
    """4.00 x 4.00, its lower side at y = 0."""
    m = Piece()
    m.part("ceiling", twin=True, copies=(again(turn=("y", 180.0)),))
    m.add(cube(0, 2, 0.0, 0.2, 0, 2, 0), "cream")
    m.fine(lambda: [cube(a + 0.02, b - 0.02, -0.04, 0.05, z0 + 0.02, z1 - 0.02, 0.02) for a, b in ((0.0, 1.0), (1.0, 2.0)) for z0, z1 in ((0.0, 0.62), (1.18, 2.0))], "cream")
    m.add(cube(0, 2, -0.10, 0.02, 0.66, 1.14, 0.03), "pearl")
    m.glow(cube(0.12, 1.88, -0.125, -0.08, 0.80, 1.00, 0), 2)
    m.part("pipe", twin=True)
    m.add(sh.drum(0.035, 0, 2.0, "x", 8, (0, -0.06, 0)), "copper")
    return m


def console(_only=()):
    """Where one flies it from, standing: 1.50 wide and 1.15 high. It looks at +Z."""
    m = Piece()
    m.part("desk", twin=True)
    m.add(side([(-0.30, 0), (0.16, 0), (0.16, 0.10), (0.02, 0.55), (0.40, 0.84), (0.40, 0.92), (-0.12, 1.10), (-0.30, 1.10)], 0, 0.75), "wall")
    m.fine(lambda: side([(-0.31, 0.02), (0.17, 0.02), (0.17, 0.11), (0.03, 0.55), (0.41, 0.84), (0.41, 0.925), (-0.12, 1.11), (-0.31, 1.11)], 0.66, 0.72), "navy")
    lean = np.degrees(np.arctan2(0.18, 0.52))
    up = lambda solid: solid.turn("x", lean, (0, 0.92, 0.40))
    m.fine(lambda: [up(cube(x, x + 0.05, 0.915, 0.945, z, z + 0.05, 0.008)) for x in (0.40, 0.48, 0.56) for z in (0.0, 0.08, 0.16, 0.24)], "amber")
    m.fine(lambda: up(cube(0.0, 0.34, 0.90, 0.935, -0.06, 0.30, 0.01)), "ink")
    m.glow(up(cube(0.0, 0.30, 0.92, 0.944, -0.03, 0.27, 0)), 0)
    m.part("stick")
    m.add(hose([(0.50, 0.92, 0.33), (0.50, 1.05, 0.34), (0.50, 1.12, 0.31)], 0.022, 8, 4), "ink")
    return m


def chest(_only=()):
    """Tied to the floor: 1.10 x 0.62 x 0.62."""
    m = Piece()
    m.part("chest")
    m.add(cube(-0.55, 0.55, 0.0, 0.42, -0.31, 0.31, 0.03), "teal")
    m.add(cube(-0.56, 0.56, 0.44, 0.62, -0.32, 0.32, 0.04), "pearl")
    m.fine(lambda: cube(-0.53, 0.53, 0.40, 0.46, -0.29, 0.29, 0), "ink")
    m.fine(lambda: [cube(x - 0.05, x + 0.05, 0.0, 0.64, -0.335, 0.335, 0.01) for x in (-0.33, 0.33)], "navy")
    m.fine(lambda: [cube(x - 0.07, x + 0.07, 0.36, 0.50, 0.30, 0.35, 0.01) for x in (-0.33, 0.33)], "steel")
    return m
