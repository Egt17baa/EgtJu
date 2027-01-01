"""The cargo deck at work: the line of hooks that takes the containers around the hall, the mouths by which they come and go, and the machine
that goes along the shelves and puts each box in its place. What moves is made around the point that its place gives: see
src/levels/cargo_works.gd."""
import numpy as np

from .. import shapes as sh
from ..model import again
from ..room_model import Piece, bolts, cube, grid, half_of, hull, side, slant

#: The pieces of this set, in the order in which they are made.
PIECES = ("mouth", "line", "carrier", "mast", "fork", "hatch", "belt")
_HALL = ((-3, 1.6, 9), (3, 1.6, 9), (0, 1.6, 20), (-9, 1.6, 14), (9, 1.6, 14), (0, 1.6, 40), (-12, 1.6, 30), (12, 1.6, 30))
SEEN = {"mouth": tuple((x, y - 9.0, z) for x, y, z in _HALL)}
CYAN, WHITE, WARM, AMBER = 0, 1, 2, 3
BACK = (again(turn=("y", 180.0)),)
#: How far under its rail what a carrier holds starts, and how high the shelves are over the rail of the machine.
HOLD = 1.55


def _stripes(x0, x1, y0, y1, z, wide, lean):
    made = []
    for x in np.arange(x0, x1, wide * 2):
        b = min(x + wide, x1)
        made.append(slant([(x, y0), (b, y0), (min(b + lean, x1), y1), (min(x + lean, x1), y1)], z - 0.02, z + 0.014))
    return made


def mouth(_only=()):
    """In the wall, where the line comes out: it looks at +z, and y = 0 is the line."""
    m = Piece()
    m.part("frame", twin=True, share=0.9)
    low, high, half = -4.85, 0.75, 1.72
    m.add(slant([(half, low), (half + 0.55, low - 0.1), (half + 0.55, high - 0.1), (half - 0.15, high + 0.6), (0, high + 0.6), (0, high), (half - 0.3, high), (half, high - 0.3)], 0.0, 1.0), "cream")
    m.add(slant([(0, low - 0.5), (half + 0.1, low - 0.5), (half + 0.55, low - 0.1), (half, low), (0, low)], 0.0, 1.15), "honey")
    m.fine(lambda: _stripes(0.0, half, low - 0.44, low - 0.06, 1.15, 0.2, 0.2), "ink")
    m.fine(lambda: bolts(grid((half + 0.28,), (-4.2, -2.8, -1.4, 0.0), 1.0), (0, 0, 1), 0.07), "gun")
    m.add(cube(0, half, low, high, 0.0, 0.06, 0), "ink")
    # Its strips of rubber.
    m.add([cube(x + 0.02, x + 0.27, low + 0.1, -0.35, 0.34, 0.4, 0) for x in np.arange(0.0, half - 0.1, 0.29)], "slate")
    m.glow(slant([(half + 0.1, low + 0.4), (half + 0.2, low + 0.4), (half + 0.2, high - 0.5), (half + 0.1, high - 0.5)], 0.97, 1.03), CYAN)
    m.glow(cube(0.25, 0.75, high + 0.2, high + 0.4, 0.98, 1.06, 0), AMBER)
    return m


def line(_only=()):
    """The rail of the hooks: a stretch of 9.5 metres along z, with what holds it to the roof, 1.65 over it."""
    m = Piece()
    half = 4.75
    m.part("rail", twin=True, share=0.7)
    m.add(cube(0, 0.1, 0.0, 0.5, -half, half, 0), "navy")
    m.add(cube(0, 0.28, -0.08, 0.04, -half, half, 0), "honey")
    m.add(cube(0, 0.28, 0.46, 0.58, -half, half, 0), "navy")
    m.part("hanger", twin=True, share=0.8)
    for z in (-2.4, 2.4):
        m.add(side([(z - 0.5, 1.65), (z + 0.5, 1.65), (z + 0.24, 0.52), (z - 0.24, 0.52)], 0, 0.2), "slate")
        m.add(cube(0, 0.36, 0.36, 0.66, z - 0.3, z + 0.3, 0.03), "slate")
    return m


def carrier(_only=()):
    """It rolls on the rail, and holds a box by its corners. y = 0 is the line; the box starts 1.55 under it."""
    m = Piece()
    m.part("truck", twin=True, copies=BACK, share=1.0)
    m.add(cube(0.3, 0.52, -0.34, 0.34, 0, 0.55, 0.04), "slate")
    m.add(cube(0, 0.52, -0.42, -0.16, 0, 0.5, 0.03), "honey")
    m.add(sh.drum(0.15, 0.1, 0.34, axis="x", around=14, at=(0, 0.19, 0.32)), "steel")
    m.part("stem", twin=True, copies=BACK, share=1.0)
    m.add(sh.rod((0.3, -0.35, 0.2), (0.3, -1.1, 0.2), 0.05, 8), "steel")
    m.part("grip", twin=True, copies=BACK, share=1.0)
    m.add(cube(0, 0.98, -1.4, -1.12, 0, 0.3, 0.03), "honey")
    m.add(cube(0.0, 0.22, -1.38, -1.14, 0.3, 1.7, 0.02), "honey")
    m.add(cube(0, 0.98, -1.4, -1.12, 1.55, 1.85, 0.03), "honey")
    m.add(cube(0.78, 0.98, -1.68, -1.3, 1.6, 1.84, 0.03), "slate")
    m.add(cube(0.78, 0.98, -1.68, -1.3, 0.0, 0.26, 0.03), "slate")
    m.glow(cube(0.0, 0.3, -1.32, -1.2, 1.84, 1.88, 0), AMBER)
    return m


def mast(_only=()):
    """It goes along the shelves on a rail at their foot: y = 0 there, the shelves at -z, and 4.6 metres high."""
    m = Piece()
    m.part("truck", twin=True, share=1.0)
    m.add(hull([(0, -0.3, -0.2), (1.45, -0.3, -0.2), (1.45, -0.3, 0.42), (0, -0.3, 0.42), (0, 0.32, -0.2), (1.2, 0.32, -0.2), (1.2, 0.32, 0.42), (0, 0.32, 0.42)]), "honey")
    m.fine(lambda: _stripes(0.05, 1.2, -0.24, 0.06, 0.42, 0.18, 0.18), "ink")
    m.add([sh.drum(0.2, -0.28, 0.5, axis="z", around=16, at=(x, -0.32, 0)) for x in (0.5, 1.1)], "slate")
    m.part("mast", twin=True, share=1.0)
    m.add(cube(0.95, 1.2, 0.3, 4.4, 0.0, 0.34, 0.03), "white")
    m.add(cube(0.99, 1.16, 0.4, 4.3, 0.33, 0.37, 0), "slate")
    m.add(cube(0, 1.25, 4.3, 4.6, -0.04, 0.38, 0.04), "honey")
    m.add(sh.rod((0.55, 0.3, 0.17), (0.55, 4.3, 0.17), 0.035, 6), "steel")
    m.glow(cube(0, 0.5, 4.4, 4.5, 0.37, 0.41, 0), AMBER)
    return m


def fork(_only=()):
    """What goes up and down that mast, with the arms that go into the shelves: y = 0 is where the box stands."""
    m = Piece()
    m.part("frame", twin=True, share=1.0)
    m.add(cube(0.86, 1.28, -0.2, 0.7, -0.08, 0.46, 0.04), "azure")
    m.add(cube(0, 0.95, -0.13, 0.0, 0.02, 0.4, 0.03), "azure")
    m.add(cube(0.45, 0.68, -0.14, -0.02, -1.5, 0.2, 0.02), "steel")
    m.glow(cube(0.95, 1.18, 0.3, 0.5, 0.45, 0.49, 0), CYAN)
    return m


def hatch(_only=()):
    """In a place of the shelves, which is 2.3 metres wide and 1.8 high: what comes or goes by it does through its strips. y = 0 is its floor."""
    m = Piece()
    m.part("frame", twin=True, share=0.9)
    m.add(slant([(0.9, 0), (1.15, 0), (1.15, 1.8), (0, 1.8), (0, 1.62), (0.76, 1.62), (0.9, 1.48)], -2.0, -1.72), "navy")
    m.add(cube(0, 0.9, 0, 0.1, -2.0, -1.6, 0.02), "honey")
    m.add([cube(x + 0.01, x + 0.21, 0.1, 1.64, -2.0, -1.96, 0) for x in np.arange(0.0, 0.85, 0.22)], "ink")
    m.glow(cube(0.0, 0.45, 1.66, 1.76, -1.72, -1.68, 0), AMBER)
    m.glow(cube(0.98, 1.05, 0.25, 1.4, -1.72, -1.68, 0), CYAN)
    return m


def belt(_only=()):
    """Where the small cargo is looked at: a belt that comes out of a box and goes into another one, by under an arch of light. It is
    5.8 metres long, in x, and is seen from +z."""
    m = Piece()
    half = 2.9
    m.part("belt", twin=True, share=1.0)
    m.add(cube(0, half - 0.1, 0.74, 0.86, -0.56, 0.56, 0.02), "ink")
    for z in (-0.66, 0.66):
        m.add(cube(0, half - 0.1, 0.58, 0.95, z - 0.1, z + 0.1, 0.03), "honey")
    m.fine(lambda: bolts(grid((0.35, 0.95, 1.55), (0.76,), 0.76), (0, 0, 1), 0.05), "gun")
    m.add([side([(-0.62, 0), (0.62, 0), (0.5, 0.6), (-0.5, 0.6)], x - 0.1, x + 0.1) for x in (0.9,)], "slate")
    m.part("box", twin=True, share=1.0)
    m.add(side([(-0.95, 0), (1.0, 0), (1.0, 1.75), (0.8, 2.0), (-0.95, 2.0)], 1.75, half), "cream")
    m.add(cube(1.68, 1.78, 0.9, 1.72, -0.66, 0.66, 0), "ink")
    m.add(cube(1.62, half + 0.03, 0, 0.28, -0.9, 1.06, 0.03), "navy")
    m.add(cube(1.62, 1.80, 1.72, 2.06, -0.8, 1.04, 0.03), "azure")
    m.add([cube(1.64, 1.68, 0.98, 1.7, z, z + 0.24, 0) for z in np.arange(-0.64, 0.5, 0.26)], "ink")
    m.glow(cube(1.95, 2.7, 1.2, 1.32, 1.0, 1.04, 0), AMBER)
    m.fine(lambda: bolts(grid((1.9, 2.75), (0.45, 1.6), 1.0), (0, 0, 1), 0.05), "gun")
    m.part("arch", twin=True, share=1.0)
    for z in (-0.95, 0.95):
        m.add(cube(0, 0.24, 0, 2.2, z - 0.14, z + 0.14, 0.03), "white")
    m.add(cube(0, 0.3, 2.05, 2.4, -1.12, 1.12, 0.05), "azure")
    m.glow(cube(0, 0.1, 2.0, 2.06, -0.7, 0.7, 0), CYAN)
    m.glow(cube(0, 0.07, 0.5, 1.9, 1.09, 1.12, 0), CYAN)
    return m
