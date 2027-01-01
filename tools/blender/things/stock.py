"""What is left around in the rooms of the station, and where one takes cover. Each thing fills the box that stops who walks into it,
whose size is that of its name here: its middle is at x = z = 0, and it stands on y = 0."""
import numpy as np

from .. import shapes as sh
from ..model import again
from ..room_model import Piece, bolts, cube, grid, half_of, hose, panels, side, slant

#: The pieces of this set, in the order in which they are made.
PIECES = ("vessel", "crate", "box", "case", "container", "engine", "drum", "bottles", "barrier", "lamp")
CYAN, WHITE, WARM, AMBER = 0, 1, 2, 3
BACK = (again(turn=("y", 180.0)),)


def vessel(_only=()):
    """A bottle of coolant lying on its cradle: 1.83 x 1.80 x 4.18."""
    m = Piece()
    m.part("body", twin=True, copies=BACK)
    turned = lambda profile: sh.lathe(profile, axis="z", around=40, at=(0, 1.02, 0))
    quarter = lambda solid: _quarter(solid)
    m.add(quarter(turned([(0, -2.02), (0.35, -2.02), (0.62, -1.9), (0.78, -1.65), (0.78, 1.65), (0.62, 1.9), (0.35, 2.02), (0, 2.02)])), "white")
    m.add(quarter(turned([(0.76, 0.45), (0.8, 0.45), (0.8, 0.95), (0.76, 0.95)])), "azure")
    m.add(quarter(turned([(0.0, 1.95), (0.22, 1.95), (0.22, 2.09), (0, 2.09)])), "copper")
    m.glow(cube(0.0, 0.05, 1.79, 1.815, 0.0, 0.42, 0), CYAN)
    m.part("cradle", twin=True, copies=BACK)
    m.add(slant([(0, 0), (0.9, 0), (0.9, 0.5), (0.74, 0.86), (0.6, 0.5), (0.0, 0.3)], 1.1, 1.42), "slate")
    m.add(cube(0.62, 0.88, 0.0, 0.2, 0, 1.1), "slate")
    m.add(half_of(turned([(0.76, 1.2), (0.84, 1.2), (0.84, 1.32), (0.76, 1.32)])), "gun")
    m.fine(lambda: bolts([(0.45, 0.15, 1.42), (0.8, 0.15, 1.42), (0.8, 0.45, 1.42)], (0, 0, 1)), "steel")
    return m


def _quarter(solid):
    points = solid._points()
    faces = [tuple(f.vertices) for f in solid.thing.data.polygons if (points[list(f.vertices)][:, [0, 2]].mean(0) > 1e-4).all()
             or (points[list(f.vertices)][:, 0].mean() > 1e-4 and np.ptp(points[list(f.vertices)][:, 2]) > 2.0)]
    return sh.from_faces(np.maximum(points, [0, -99, 0]), faces)


def _chest(m, x, y, z, coat, lid, ribs, band=None):
    """A box with corners, ribs, a lid and its latches. Half of x, and its image."""
    h, d = x / 2, z / 2
    m.part("body", twin=True, copies=BACK)
    m.add(cube(0, h - 0.05, 0.08, y * 0.74, 0, d - 0.05, 0.03), coat)
    m.add(cube(0, h - 0.02, y * 0.76, y - 0.02, 0, d - 0.02, 0.04), lid)
    m.add(cube(0, h - 0.07, y * 0.73, y * 0.77, 0, d - 0.07, 0), "gun")
    m.add(cube(h - 0.2, h, 0.0, y * 0.74, d - 0.2, d, 0.03), "slate")
    m.add(cube(h - 0.22, h, y * 0.76, y, d - 0.22, d, 0.03), "slate")
    for a in ribs:
        m.add(cube(h - 0.06, h - 0.01, 0.1, y * 0.72, a - 0.05, a + 0.05, 0.015), lid)
    m.fine(lambda: cube(0, h - 0.3, y - 0.03, y + 0.01, 0, d - 0.3, 0.03), coat)
    if band:
        m.add(cube(h - 0.055, h - 0.03, y * 0.3, y * 0.5, 0, d - 0.35, 0), band)
    m.part("latch", twin=True, copies=BACK, share=1.3)
    m.add(cube(h * 0.3, h * 0.3 + 0.16, y * 0.58, y * 0.88, d - 0.05, d + 0.0, 0.02), "gun")
    m.fine(lambda: cube(h * 0.3 + 0.04, h * 0.3 + 0.12, y * 0.62, y * 0.72, d - 0.02, d + 0.02, 0.01), "steel")
    m.glow(cube(0, h * 0.18, y * 0.84, y * 0.89, d - 0.03, d - 0.005, 0), CYAN)


def crate(_only=()):
    """1.67 x 1.07 x 2.91."""
    m = Piece()
    _chest(m, 1.665, 1.068, 2.912, "white", "navy", (0.0, 0.5, 1.0), "azure")
    return m


def box(_only=()):
    """1.20 x 0.92 x 2.49."""
    m = Piece()
    _chest(m, 1.202, 0.917, 2.487, "azure", "white", (0.0, 0.45, 0.9))
    return m


def case(_only=()):
    """1.08 x 0.72 x 2.03."""
    m = Piece()
    _chest(m, 1.084, 0.717, 2.029, "pearl", "slate", (0.0, 0.6), "copper")
    return m


def container(_only=()):
    """2.50 x 2.49 x 4.90."""
    m = Piece()
    m.part("frame", twin=True, copies=BACK)
    for y in (0.0, 2.3):
        m.add(cube(1.05, 1.25, y, y + 0.186, 0, 2.45, 0.03), "navy")
        m.add(cube(0, 1.05, y, y + 0.186, 2.25, 2.45, 0.03), "navy")
    m.add(cube(1.03, 1.25, 0.18, 2.3, 2.23, 2.45, 0.03), "navy")
    m.part("side", twin=True, copies=BACK)
    wave = [(0, 1.1)]
    step = 0.28
    for k in range(8):
        z = k * step
        wave += [(z + 0.05, 1.1), (z + 0.1, 1.19), (z + 0.2, 1.19), (z + 0.25, 1.1)]
    wave += [(2.24, 1.1), (2.24, 1.0), (0, 1.0)]
    m.add(sh.prism(wave, 0.18, 2.3, "y"), "white")
    m.add(cube(1.17, 1.215, 1.0, 1.55, 0.0, 1.3, 0.01), "azure")
    m.part("top", twin=True, copies=BACK, share=0.7)
    m.add(cube(0, 1.05, 2.32, 2.43, 0, 2.25, 0.02), "pearl")
    m.fine(lambda: [cube(0.05, 1.0, 2.42, 2.47, z, z + 0.12, 0.02) for z in (0.3, 0.9, 1.5, 2.05)], "pearl")
    m.part("door", twin=True, copies=BACK)
    m.add(cube(0, 1.03, 0.18, 2.3, 2.25, 2.33, 0.02), "white")
    m.add(cube(0.16, 0.9, 0.32, 1.0, 2.32, 2.36, 0.02), "azure")
    m.add([sh.tube([(x, 0.22, 2.38), (x, 2.26, 2.38)], 0.032, 10) for x in (0.1, 0.96)], "steel")
    m.add(cube(0.08, 0.4, 1.12, 1.24, 2.36, 2.43, 0.02), "gun")
    m.glow(cube(0.3, 0.8, 1.9, 1.97, 2.32, 2.35, 0), CYAN)
    return m


def engine(_only=()):
    """What moves the air under the floor: 2.37 x 1.86 x 1.25."""
    m = Piece()
    m.part("block", twin=True)
    m.add(cube(0, 1.18, 0, 0.3, -0.62, 0.62, 0.04), "slate")
    m.add(cube(0, 0.62, 0.3, 1.5, -0.5, 0.42, 0.06), "white")
    m.add(side([(-0.62, 1.5), (0.5, 1.5), (0.3, 1.86), (-0.45, 1.86)], 0, 0.5), "navy")
    m.fine(lambda: [cube(0.08, 0.52, y, y + 0.05, 0.4, 0.46, 0.01) for y in np.arange(0.5, 0.95, 0.11)], "slate")
    m.glow(cube(0.0, 0.3, 1.2, 1.3, 0.41, 0.44, 0), CYAN)
    m.part("fan", twin=True)
    m.add(sh.lathe([(0, 0.3), (0.42, 0.3), (0.46, 0.36), (0.46, 1.3), (0.38, 1.42), (0, 1.42)], around=32, at=(0.72, 0, 0.1)), "pearl")
    m.add([sh.lathe([(0.44, y), (0.5, y), (0.5, y + 0.14), (0.44, y + 0.14)], around=32, at=(0.72, 0, 0.1)) for y in (0.45, 0.8, 1.15)], "copper")
    m.add(hose([(0.72, 1.4, 0.1), (0.72, 1.66, 0.0), (0.6, 1.72, -0.2), (0.3, 1.7, -0.3)], 0.14, 14, 8), "azure")
    return m


def drum(_only=()):
    """0.56 x 0.90 x 0.56."""
    m = Piece()
    m.part("body", twin=True, copies=BACK, share=1.2)
    turned = sh.lathe([(0, 0), (0.25, 0), (0.28, 0.03), (0.28, 0.07), (0.255, 0.1), (0.255, 0.3), (0.28, 0.33), (0.255, 0.36), (0.255, 0.56), (0.28, 0.59), (0.255, 0.62), (0.255, 0.8), (0.28, 0.83),
                      (0.28, 0.9), (0.24, 0.9), (0.24, 0.86), (0, 0.86)], around=24)
    points = turned._points()
    faces = [tuple(f.vertices) for f in turned.thing.data.polygons if (points[list(f.vertices)][:, [0, 2]].mean(0) > 1e-4).all()]
    m.add(sh.from_faces(points, faces), "azure")
    m.part("cap", share=1.2)
    m.add(sh.drum(0.05, 0.85, 0.89, around=16, at=(0.13, 0, 0.05)), "steel")
    return m


def bottles(_only=()):
    """Three, held together: 0.52 x 1.42 x 0.55."""
    m = Piece()
    spots = ((-0.13, 0.13), (0.13, 0.13), (0.0, -0.12))
    m.part("bottle", copies=tuple(again(move=(x + 0.13, 0, z - 0.13)) for x, z in spots[1:]), share=1.2)
    m.add(sh.lathe([(0, 0.03), (0.12, 0.03), (0.125, 0.08), (0.125, 1.08), (0.08, 1.2), (0.04, 1.23), (0.04, 1.3), (0, 1.3)], around=24, at=(-0.13, 0, 0.13)), "white")
    m.add(sh.lathe([(0.12, 0.85), (0.129, 0.85), (0.129, 1.0), (0.12, 1.0)], around=24, at=(-0.13, 0, 0.13)), "copper")
    m.add(sh.drum(0.06, 1.28, 1.41, around=12, at=(-0.13, 0, 0.13)), "gun")
    m.part("rack", twin=True)
    m.add(cube(0, 0.258, 0, 0.05, -0.27, 0.275, 0.015), "slate")
    for y in (0.35, 0.78):
        m.add(sh.prism([(0.255, 0), (0.27, 0), (0.27, 0.26), (-0.255, 0.14), (-0.255, 0), (-0.24, 0), (-0.24, 0.13), (0.255, 0.245)], y, y + 0.07, "y"), "navy")
    return m


def barrier(_only=()):
    """A shield of metal that folds: 2.89 x 1.52 x 0.48."""
    m = Piece()
    m.part("plate", twin=True)
    m.add(panels((0, 0.72, 1.28), (0.14, 0.72, 1.3), -0.06, 0.08), "white")
    m.add(cube(1.28, 1.44, 0.08, 1.4, -0.1, 0.12, 0.03), "navy")
    m.add(cube(0, 1.44, 1.3, 1.52, -0.11, 0.13, 0.04), "navy")
    m.add(cube(0.1, 1.2, 0.8, 1.06, 0.07, 0.11, 0.02), "azure")
    m.add([cube(0.1, 1.2, 0.8, 1.06, -0.09, -0.05, 0.02)], "azure")
    m.glow([cube(0, 1.1, 1.385, 1.43, 0.12, 0.14, 0), cube(0, 1.1, 1.385, 1.43, -0.12, -0.10, 0)], CYAN)
    m.add(side([(-0.24, 0), (0.24, 0), (0.24, 0.07), (0.1, 0.5), (-0.08, 0.5), (-0.24, 0.07)], 0.95, 1.1), "slate")
    return m


def lamp(_only=()):
    """A lamp of work on its mast: 1.47 x 3.60 x 1.27. It looks at its z."""
    m = Piece()
    m.part("mast", twin=True)
    m.add(slant([(0, 0.0), (0.73, 0.0), (0.73, 0.1), (0.12, 0.3), (0, 0.3)], -0.1, 0.1), "slate")
    m.add(side([(0, 0.0), (0.63, 0.0), (0.63, 0.1), (0.12, 0.3), (0, 0.3)], 0, 0.09), "slate")
    m.add(side([(-0.63, 0.0), (0, 0.0), (0, 0.3), (-0.12, 0.3), (-0.63, 0.1)], 0, 0.09), "slate")
    m.add(half_of(sh.lathe([(0, 0.2), (0.09, 0.2), (0.09, 1.5), (0.06, 1.55), (0.06, 2.9), (0, 2.9)], around=16)), "pearl")
    m.add(half_of(sh.lathe([(0.08, 1.4), (0.12, 1.4), (0.12, 1.6), (0.08, 1.6)], around=16)), "copper")
    m.add(cube(0, 0.72, 2.86, 2.96, -0.06, 0.06, 0.02), "gun")
    m.part("head", twin=True)
    m.add(side([(-0.16, 3.0), (0.12, 2.9), (0.3, 3.5), (0.02, 3.6)], 0.04, 0.7), "white")
    m.glow(side([(0.13, 2.97), (0.16, 2.96), (0.3, 3.42), (0.27, 3.43)], 0.1, 0.64), WHITE)
    return m
