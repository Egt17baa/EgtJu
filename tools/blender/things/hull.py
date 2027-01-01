"""What the station is made of outside, as large as it is: the beach has it before one's eyes, and the endings from afar. What is on the
drum has its wall at z = 0 and looks at +Z, with its middle at x = 0 and its lower edge at y = 0; the ring goes along x."""
import numpy as np

from .. import shapes as sh
from ..model import again
from ..room_model import Piece, bolts, cube, pane, side, slant

PIECES = ("plates", "decks", "works", "pillar", "collar", "ring", "joint", "truss", "solar", "dish", "stand", "mast", "port", "cap")
_FRONT = ((-14, 2, 16), (0, 2, 26), (14, 2, 16), (-10, -8, 16), (10, -8, 16), (0, 14, 18))
SEEN = {"plates": _FRONT, "decks": _FRONT, "works": _FRONT, "pillar": _FRONT, "collar": _FRONT, "port": _FRONT}
BACK = (again(turn=("y", 180.0)),)
#: A stretch of the drum: it has sixteen sides, and its rows are so high.
WIDE, HIGH = 10.34, 12.0
#: One of the 36 stretches of the ring, by its middle.
LONG = 13.96


def _plated(m, cuts, rows, deep=0.16, skip=()):
    """Plates that do not touch, over a wall a little darker: from afar what is seen is the hull, not its joints. cuts: for each row, where its joints are."""
    for (y0, y1), xs in zip(zip(rows, rows[1:]), cuts):
        for k, (a, b) in enumerate(zip(xs, xs[1:])):
            if (y0, k) not in skip:
                m.add(cube(a + 0.05, b - 0.05, y0 + 0.05, y1 - 0.05, 0.02, deep + 0.05 * ((k + int(y0)) % 2), 0.05), "wall")


def _row_of_bolts(y, z, x0=-4.7, x1=4.7, step=0.55):
    return bolts([(x, y, z) for x in np.arange(x0, x1 + 0.01, step)], (0, 0, 1), 0.055)


def plates(_only=()):
    """Armour: large plates, a hatch, the rungs that go up to it, and what is written nowhere: 10.34 x 12.00."""
    m, half = Piece(), WIDE / 2
    m.part("wall")
    m.add(cube(-half, half, 0, HIGH, -0.3, 0.05, 0), "pearl")
    if sh.is_fine():
        _plated(m, ((-half, -0.2, half), (-half, -0.2, 1.7, half), (-half, -0.2, half)), (0, 3.1, 9.2, 12.0))
        for y in (2.95, 9.05):
            m.add(_row_of_bolts(y, 0.17), "steel")
        m.add(cube(1.7, half - 0.25, 9.55, 9.95, 0.16, 0.25, 0.03), "amber")
        m.add([cube(x, x + 0.9, 10.5, 10.75, 0.15, 0.24, 0.02) for x in (-3.9, -2.7, -1.5)], "navy")
        m.add([cube(-4.35, -3.85, y, y + 0.06, 0.2, 0.42, 0.02) for y in np.arange(0.4, 6.0, 0.42)], "steel")
    else:
        m.add(cube(-half + 0.05, half - 0.05, 0.05, HIGH - 0.05, 0.0, 0.2, 0), "wall")
    m.part("hatch", share=1.2)
    m.add(slant([(-3.3, 6.6), (-0.9, 6.6), (-0.5, 7.0), (-0.5, 8.5), (-0.9, 8.9), (-3.3, 8.9), (-3.7, 8.5), (-3.7, 7.0)], 0.1, 0.42), "pearl")
    m.fine(lambda: slant([(-3.1, 6.85), (-1.1, 6.85), (-0.8, 7.15), (-0.8, 8.35), (-1.1, 8.65), (-3.1, 8.65), (-3.4, 8.35), (-3.4, 7.15)], 0.3, 0.46), "wall")
    m.fine(lambda: [sh.ring(0.34, 0.05, "z", (-2.1, 7.75, 0.46)), cube(-2.4, -1.8, 7.71, 7.79, 0.4, 0.49, 0.02)], "amber")
    m.part("box")
    m.add(cube(2.0, 4.1, 3.4, 5.6, 0.1, 0.75, 0.08), "pearl")
    m.fine(lambda: [cube(2.15, 3.95, y, y + 0.12, 0.70, 0.80, 0.02) for y in np.arange(3.6, 5.4, 0.26)], "steel")
    m.glow(pane(2.2, 2.8, 5.75, 5.87, 0.26), 1)
    return m


def decks(_only=()):
    """Where there is someone: three floors of windows behind their frames, and the walk before them: 10.34 x 12.00."""
    m, half = Piece(), WIDE / 2
    m.part("wall")
    m.add(cube(-half, half, 0, HIGH, -0.3, 0.05, 0), "slate")
    if sh.is_fine():
        for y in (0.0, 3.75, 7.5, 11.25):
            m.add(cube(-half + 0.04, half - 0.04, y + 0.05, y + (1.35 if y < 11 else 0.7), 0.0, 0.24, 0.05), "wall")
            m.add(_row_of_bolts(y + 0.25, 0.23), "steel")
        for y in (1.4, 5.15, 8.9):
            m.add([cube(x - 0.16, x + 0.16, y, y + 2.4, 0.0, 0.24, 0.04) for x in (-5.0, -3.35, -1.675, 0, 1.675, 3.35, 5.0)], "wall")
            m.add([cube(x + 0.18, x + 1.50, y + 1.95, y + 2.05, 0.05, 0.12, 0.01) for x in (-5.0, -3.35, -1.675, 0, 1.675, 3.35)], "gun")
    else:
        m.add(cube(-half + 0.05, half - 0.05, 0.05, HIGH - 0.05, 0.0, 0.2, 0), "wall")
    m.part("walk")
    for y in (3.95, 7.7):
        m.add(cube(-half, half, y, y + 0.16, 0.1, 1.05, 0.03), "navy")
        m.fine(lambda: [cube(x - 0.05, x + 0.05, y - 0.55, y, 0.1, 0.9, 0.02) for x in (-4.6, -2.3, 0, 2.3, 4.6)], "navy")
        m.add(cube(-half, half, y + 1.0, y + 1.07, 0.95, 1.02, 0), "amber")
        m.fine(lambda: [cube(x - 0.03, x + 0.03, y, y + 1.05, 0.95, 1.02, 0) for x in np.arange(-4.9, 5.0, 1.09)], "amber")
    # Who is at home: not everywhere.
    lit = ((1.4, (0, 1, 3, 4)), (5.15, (1, 2, 3, 5)), (8.9, (0, 2, 4, 5)))
    for y, which in lit:
        for k in which:
            x = (-5.0, -3.35, -1.675, 0, 1.675, 3.35)[k]
            m.glow(pane(x + 0.24, x + 1.44, y + 0.25, y + 1.85, 0.235), 2)
    return m


def works(_only=()):
    """Where its pipes go up, between two tanks and some fins that throw heat: 10.34 x 12.00."""
    m, half = Piece(), WIDE / 2
    m.part("wall")
    m.add(cube(-half, half, 0, HIGH, -0.3, 0.05, 0), "navy")
    m.fine(lambda: [cube(-half + 0.04, half - 0.04, y, y + 0.5, 0.0, 0.13, 0.04) for y in (0.1, 5.75, 11.4)], "wall")
    m.fine(lambda: [cube(x - 0.1, x + 0.1, 0.6, 11.4, 0.0, 0.12, 0.03) for x in (-4.9, -1.7, 1.9, 4.9)], "slate")
    m.part("tanks")
    for y in (0.9, 6.5):
        m.add(sh.lathe([(0, 0), (0.55, 0.06), (1.05, 0.45), (1.12, 0.9), (1.12, 3.4), (1.05, 3.85), (0.55, 4.24), (0, 4.3)], "y", 20, (-3.3, y, 0.9)), "pearl")
        m.fine(lambda: [sh.ring(1.13, 0.05, "y", (-3.3, y + h, 0.9)) for h in (0.95, 2.15, 3.35)], "slate")
        m.fine(lambda: sh.drum(1.135, y + 2.5, y + 2.9, "y", 40, (-3.3, 0, 0.9)), "amber")
    m.part("pipes")
    for x, r, coat in ((-1.25, 0.20, "steel"), (-0.55, 0.32, "pearl"), (0.35, 0.32, "pearl"), (1.15, 0.20, "copper")):
        m.add(sh.drum(r, 0, HIGH, "y", 10 if r < 0.3 else 14, (x, 0, 0.42)), coat)
        m.fine(lambda: [sh.drum(r + 0.07, y, y + 0.18, "y", 20, (x, 0, 0.42)) for y in (1.5, 4.9, 8.3, 10.9)], "gun")
    m.fine(lambda: [cube(-1.6, 1.5, y, y + 0.14, 0.0, 0.12, 0.03) for y in (3.0, 6.6, 9.8)], "slate")
    m.part("fins")
    if sh.is_fine():
        m.add([cube(2.1, 4.7, y, y + 0.10, 0.1, 1.05, 0.02) for y in np.arange(1.0, 11.1, 0.36)], "steel")
        m.add([cube(x, x + 0.14, 0.9, 11.3, 0.1, 1.15, 0.03) for x in (2.05, 4.6)], "wall")
    else:
        m.add(cube(2.05, 4.74, 0.9, 11.3, 0.1, 1.1, 0), "steel")
    return m


def pillar(_only=()):
    """At the corners of the drum, from the rock to its top: 2.60 wide and 1.90 deep."""
    m = Piece()
    m.part("pillar", twin=True)
    if sh.is_fine():
        m.add(cube(0, 1.3, 0, HIGH, -0.5, 1.12, 0.05), "pearl")
        m.add(slant([(0.62, 0), (1.25, 0), (1.25, HIGH), (0.62, HIGH)], 0.3, 1.25), "wall")
        m.add([cube(0, 0.95, y, y + 0.8, 0.3, 1.32, 0.05) for y in (0.0, 3.73, 7.47, 11.2)], "wall")
        m.add([cube(0, 1.05, y + 0.30, y + 0.50, 1.25, 1.335, 0.01) for y in (0.0, 11.2)], "navy")
        m.add([sh.tube([(0.0, y + 2.26, 1.16), (0.62, y + 0.8, 1.16)], 0.11, 8) for y in (0.0, 3.73, 7.47)], "gun")
        m.add([sh.tube([(0.0, y + 2.26, 1.16), (0.62, y + 3.73, 1.16)], 0.11, 8) for y in (0.0, 3.73, 7.47)], "gun")
        m.add(bolts([(0.94, y, 1.25) for y in np.arange(1.2, 11, 0.8)], (0, 0, 1), 0.07), "steel")
    else:
        m.add(slant([(0, 0), (1.25, 0), (1.25, HIGH), (0, HIGH)], -0.5, 1.25), "wall")
    return m


def collar(_only=()):
    """Around the drum, where a part of it ends: 10.34 (and its corners) x 2.40, and 1.60 out, with its line of lamps."""
    m, half = Piece(), WIDE / 2 + 0.34
    m.part("collar")
    m.add(side([(-0.2, 0), (0.9, 0), (1.6, 0.6), (1.6, 1.8), (0.9, 2.4), (-0.2, 2.4)], -half, half), "amber")
    m.fine(lambda: [side([(1.0, 0.02), (1.68, 0.58), (1.68, 1.82), (1.0, 2.38), (0.8, 2.38), (0.8, 0.02)], x - 0.22, x + 0.22) for x in (-4.3, -1.45, 1.45, 4.3)], "navy")
    m.fine(lambda: _row_of_bolts(0.72, 1.6, -5.0, 5.0, 0.5) + _row_of_bolts(1.68, 1.6, -5.0, 5.0, 0.5), "steel")
    for x in (-2.87, 0, 2.87):
        m.glow(pane(x - 0.8, x + 0.8, 1.10, 1.30, 1.65), 1)
    return m


def _around_the_ring(grow=0.0):
    """Its section, z and y: z is out of the ring, which is 16.8 wide and 8.4 high."""
    return [(-7 - grow, -4.2 - grow), (7 + grow, -4.2 - grow), (8.4 + grow, -2.4), (8.4 + grow, 2.4), (7 + grow, 4.2 + grow), (-7 - grow, 4.2 + grow), (-8.4 - grow, 2.4), (-8.4 - grow, -2.4)]


def ring(_only=()):
    """A stretch of where people lived: 13.96 long, and a little more, as its joints cover its ends. +Z is out."""
    m, half = Piece(), LONG / 2
    m.part("hull")
    m.add(side(_around_the_ring(), -half - 0.3, half + 0.3), "wall")
    if sh.is_fine():
        m.add([side(_around_the_ring(0.07), x - 0.35, x + 0.35) for x in (-3.5, 3.5)], "pearl")
        # Under it, what is seen from the ground: hatches, pipes and the seams of its plates.
        m.add([cube(x - 1.5, x + 1.5, -4.28, -4.1, z - 1.3, z + 1.3, 0.05) for x, z in ((-1.2, -4.8), (1.6, 4.6))], "navy")
        m.add([cube(-half, half, -4.27, -4.1, z - 0.28, z + 0.28, 0.06) for z in (-2.5, 2.5)], "slate")
        m.add([sh.drum(0.16, -half, half, "x", 12, (0, -4.12, z)) for z in (-1.75, 1.75)], "steel")
        m.add([cube(x - 0.05, x + 0.05, -4.27, -4.1, -6.8, 6.8, 0.01) for x in (-5.6, 0.2, 5.5)], "gun")
        m.add([cube(x - 1.0, x + 1.0, 4.1, 4.28, -2.2, 2.2, 0.05) for x in (-5.0, 0, 5.0)], "slate")
        for s in (-1, 1):
            m.add([cube(-half, half, y, y + 0.22, min(s * 8.3, s * 8.47), max(s * 8.3, s * 8.47), 0.04) for y in (-2.1, -0.11, 1.9)], "slate")
            m.add([cube(x - 0.14, x + 0.14, -2.0, 2.0, min(s * 8.3, s * 8.46), max(s * 8.3, s * 8.46), 0.04) for x in np.arange(-5.6, 5.7, 1.4)], "pearl")
    # Its windows, at both sides, and the lamps under it.
    for s, groups in ((-1, ((-5.4, -1.5), (0.1, 5.4))), (1, ((-5.4, 1.3), (2.9, 5.4)))):
        for a, b in groups:
            for y in (-1.62, 0.5):
                m.glow(pane(*(a, b)[::s], y, y + 1.0, s * 8.50), 2)
    under = lambda x0, x1, z0, z1: pane(x0, x1, z0, z1, 4.33).turn("x", 90)
    m.glow(under(-half, half, -0.22, 0.22), 0)
    for z in (-5.6, 5.9):
        m.glow(under(*((-1.2, 0.8) if z > 0 else (1.4, 3.4)), z - 0.3, z + 0.3), 1)
    return m


def joint(_only=()):
    """Between two stretches of the ring: 1.90 long."""
    m = Piece()
    m.part("joint")
    m.add(side(_around_the_ring(0.55), -0.95, 0.95), "slate")
    m.fine(lambda: [side(_around_the_ring(0.62), x - 0.14, x + 0.14) for x in (-0.72, 0.72)], "pearl")
    m.fine(lambda: [cube(-0.5, 0.5, -4.83, -4.6, z - 0.7, z + 0.7, 0.06) for z in (-5.2, 0, 5.2)], "amber")
    return m


def truss(_only=()):
    """A stretch of a spoke of the ring: 6.00 long, 4.50 wide and 3.60 high, open, with the tube where one went along within it."""
    m, x = Piece(), 3.0
    m.part("truss", share=0.8)
    for y in (-1.6, 1.6):
        for z in (-2.05, 2.05):
            m.add(cube(-x, x, y - 0.2, y + 0.2, z - 0.2, z + 0.2, 0.04), "wall")
    for z in (-2.05, 2.05):
        m.add(sh.tube([(-x, -1.6, z), (0, 1.6, z), (x, -1.6, z)], 0.13, 6), "pearl")
    for y in (-1.6, 1.6):
        m.add(sh.tube([(-x, y, -2.05), (0, y, 2.05), (x, y, -2.05)], 0.13, 6), "pearl")
    m.part("tube", share=0.8)
    m.add(sh.drum(1.05, -x, x, "x", 14), "slate")
    m.fine(lambda: [sh.drum(1.12, c - 0.12, c + 0.12, "x", 32) for c in (-2.0, 0.0, 2.0)], "steel")
    return m


def solar(_only=()):
    """One of its wings, on a boom that goes along x: 15.60 x 21.00, with its cells at both sides."""
    m, hx, hz = Piece(), 7.8, 21.0
    m.part("cells", copies=())
    if sh.is_fine():
        m.add(cube(-hx, hx, -0.09, 0.09, 1.0, hz, 0.02), "slate")
        for s in (-1, 1):
            m.add([cube(a + 0.10, a + 1.82, min(s * 0.05, s * 0.14), max(s * 0.05, s * 0.14), z + 0.10, z + 1.52, 0.02) for a in np.arange(-hx + 0.06, hx - 1, 1.92) for z in np.arange(1.15, hz - 1, 1.62)], "solar")
            m.add([cube(a - 0.03, a + 0.03, min(s * 0.1, s * 0.15), max(s * 0.1, s * 0.15), 1.1, hz - 0.1, 0) for a in np.arange(-hx + 1.02, hx, 1.92)], "steel")
    else:
        m.add(cube(-hx, hx, -0.12, 0.12, 1.0, hz, 0), "solar")
    m.part("frame")
    m.add(cube(-0.28, 0.28, -0.28, 0.28, 0, hz, 0.05), "pearl")
    for z in (1.0, hz - 0.1):
        m.add(cube(-hx - 0.1, hx + 0.1, -0.2, 0.2, z - 0.2, z + 0.2, 0.05), "pearl")
    return m


def dish(_only=()):
    """What turns of the large antenna: a bowl 9.00 wide that looks at +Z, around the origin."""
    m = Piece()
    m.part("bowl", share=1.2)
    m.add(sh.lathe([(0, 0.55), (1.6, 0.72), (3.1, 1.35), (4.1, 2.15), (4.5, 2.65), (4.5, 2.85), (4.3, 2.85), (3.0, 1.75), (1.5, 1.08), (0, 0.9)], "z", 28), "pearl")
    m.fine(lambda: [sh.tube([(np.cos(a) * r, np.sin(a) * r, z) for r, z in ((0.5, 0.50), (1.6, 0.68), (3.1, 1.31), (4.2, 2.2))], 0.07, 6) for a in np.arange(12) * np.pi / 6], "slate")
    m.fine(lambda: [sh.ring(r, 0.035, "z", (0, 0, z)) for r, z in ((1.5, 1.09), (3.0, 1.76))], "slate")
    m.part("eye")
    for a in np.radians((90, 210, 330)):
        m.add(sh.tube([(np.cos(a) * 3.3, np.sin(a) * 3.3, 1.98), (0, 0, 4.9)], 0.085, 5), "gun")
    m.add(sh.lathe([(0, 4.3), (0.35, 4.45), (0.42, 5.1), (0.2, 5.4), (0, 5.4)], "z", 12), "amber")
    m.part("heart")
    m.add(cube(-0.8, 0.8, -0.8, 0.8, -1.0, 0.7, 0.15), "navy")
    m.add(sh.drum(0.45, -1.35, 1.35, "x", 14), "steel")
    return m


def stand(_only=()):
    """The fork that holds the dish at 4.20, and turns with it."""
    m = Piece()
    m.part("fork", twin=True)
    m.add(side([(-0.7, 0.9), (0.7, 0.9), (0.45, 4.7), (-0.45, 4.7)], 1.0, 1.45), "wall")
    m.fine(lambda: sh.drum(0.62, 1.4, 1.52, "x", 24, (0, 4.2, 0)), "amber")
    m.part("foot")
    m.add(sh.lathe([(0, 0), (2.1, 0), (2.1, 0.5), (1.6, 0.9), (1.6, 1.2), (0, 1.2)], "y", 20), "slate")
    m.fine(lambda: bolts([(np.cos(a) * 1.85, 0.5, np.sin(a) * 1.85) for a in np.arange(12) * np.pi / 6], (0, 1, 0), 0.1), "steel")
    return m


def mast(_only=()):
    """Antennas: 17.00 high, thinner and thinner, with its light at the top."""
    m = Piece()
    m.part("mast", share=0.8)
    m.add(sh.lathe([(0, 0), (1.1, 0), (0.7, 1.2), (0, 1.2)], "y", 10), "slate")
    for a in np.radians((90, 210, 330)):
        m.add(sh.tube([(np.cos(a) * 0.62, 0.8, np.sin(a) * 0.62), (np.cos(a) * 0.16, 12.0, np.sin(a) * 0.16)], 0.08, 4), "pearl")
    m.fine(lambda: [sh.ring(0.62 - 0.042 * (y - 0.8), 0.045, "y", (0, y, 0)) for y in np.arange(1.8, 12, 1.0)], "pearl")
    m.add(sh.drum(0.07, 11.6, 16.6, "y", 6), "steel")
    for y, long in ((6.5, 2.3), (9.2, 1.7), (12.4, 1.1)):
        m.add(cube(-long, long, y - 0.05, y + 0.05, -0.05, 0.05, 0), "steel")
        m.add([cube(s * long - 0.06, s * long + 0.06, y - 0.7, y + 0.7, -0.06, 0.06, 0) for s in (-1, 1)], "amber")
    m.glow(sh.drum(0.16, 16.6, 16.9, "y", 6), 3)
    return m


def port(_only=()):
    """Where ships came: a neck that comes 5.20 out of the wall, with its claws and its lamps, 7.00 wide."""
    m = Piece()
    m.part("neck")
    m.add(sh.lathe([(0, 0), (3.5, 0), (3.5, 0.5), (2.5, 1.1), (2.5, 3.9), (3.0, 4.4), (3.0, 5.0), (2.2, 5.0), (2.0, 4.5), (0, 4.5)], "z", 24, (0, 0, 0)), "wall")
    m.fine(lambda: [sh.ring(2.50, 0.07, "z", (0, 0, z)) for z in (1.4, 1.8, 2.2, 2.6, 3.0, 3.4)], "slate")
    m.fine(lambda: sh.lathe([(2.95, 4.5), (3.06, 4.5), (3.06, 4.8), (2.95, 4.8)], "z", 40), "amber")
    m.part("claws", copies=tuple(again(turn=("z", 90.0 * k)) for k in range(1, 4)))
    m.add(side([(4.1, 2.5), (5.2, 2.9), (5.9, 2.5), (5.9, 2.25), (5.2, 2.4), (4.6, 2.3)], -0.35, 0.35), "navy")
    for a in np.radians((45, 135, 225, 315)):
        m.glow(sh.drum(0.26, 4.9, 5.12, "z", 8, (np.cos(a) * 2.6, np.sin(a) * 2.6, 0)), 1)
    return m


def cap(_only=()):
    """One of the sixteen parts of the top of the drum, seen from its axis: from a radius of 26.00, at z = 0, to one of 9.00, 14.00 higher."""
    m = Piece()
    half, small = WIDE / 2, 9.0 * np.tan(np.pi / 16)
    points = [(-half, 0, 0), (half, 0, 0), (half * 0.86, 6.0, -3.6), (small, 14.0, -17.0), (-small, 14.0, -17.0), (-half * 0.86, 6.0, -3.6)]

    def sheet(grow, upper, high, t0, t1):
        # A plate over the slope, from t0 to t1 of each of its two stretches.
        a, b = (np.array(points[i]) for i in ((5, 4) if upper else (0, 5)))
        p, q = a + (b - a) * t0, a + (b - a) * t1
        out = np.cross([1, 0, 0], q - p)
        out = -out / np.linalg.norm(out) if out[1] < 0 else out / np.linalg.norm(out)
        ring_ = [(p[0] + grow, p[1], p[2]), (-p[0] - grow, p[1], p[2]), (-q[0] - grow, q[1], q[2]), (q[0] + grow, q[1], q[2])]
        bottom, top = [np.array(c) - out * (0.0 if grow else 0.3) for c in ring_], [np.array(c) + out * high for c in ring_]
        return sh.hull(np.array(bottom + top))

    m.part("roof")
    m.add(sheet(0, 0, 0.05, 0, 1), "slate")
    m.add(sheet(0, 1, 0.05, 0, 1), "slate")
    m.fine(lambda: [sheet(0.12, 0, 0.11, 0.03, 0.47), sheet(0.12, 0, 0.11, 0.53, 0.97)], "wall")
    m.fine(lambda: [sheet(0.12, 1, 0.11, a, b) for a, b in ((0.02, 0.30), (0.33, 0.62), (0.65, 0.97))], "wall")
    return m
