"""The containers that the ships bring and the cargo deck sorts: of three colors, each one with the great figure of where it goes, and the
things on wheels that take them around. Their middle is at x = z = 0 and they stand on y = 0; the box that stops who walks into each one is as large as it."""
import numpy as np

from .. import shapes as sh
from ..model import again
from ..room_model import Piece, bolts, cube, side

#: The pieces of this set, in the order in which they are made.
PIECES = ("box_teal", "box_honey", "box_white", "lift", "cart")
CYAN, WHITE, WARM, AMBER = 0, 1, 2, 3
BACK = (again(turn=("y", 180.0)),)
#: Half of its width and of its length, and how high it is.
X, Z, Y = 1.55, 3.0, 3.1


def _container(coat, band, mark):
    """3.10 x 3.10 x 6.00."""
    m = Piece()
    m.part("frame", twin=True, copies=BACK, share=0.9)
    m.add(cube(X - 0.24, X - 0.02, 0.02, 0.26, 0, Z - 0.02, 0.04), "slate")
    m.add(cube(X - 0.24, X - 0.02, Y - 0.24, Y - 0.02, 0, Z - 0.02, 0.04), "slate")
    m.add(cube(0, X - 0.24, 0.02, 0.26, Z - 0.24, Z - 0.02, 0.04), "slate")
    m.add(cube(0, X - 0.24, Y - 0.24, Y - 0.02, Z - 0.24, Z - 0.02, 0.04), "slate")
    m.add(cube(X - 0.28, X - 0.02, 0.26, Y - 0.24, Z - 0.28, Z - 0.02, 0.04), "slate")
    # Its corners, that the machines take.
    for y in (0.0, Y - 0.42):
        m.add(cube(X - 0.4, X + 0.0, y, y + 0.42, Z - 0.4, Z + 0.0, 0.05), "steel")
        m.fine(lambda: [cube(X - 0.03, X + 0.02, y + 0.12, y + 0.3, Z - 0.28, Z - 0.1, 0.02), cube(X - 0.28, X - 0.1, y + 0.12, y + 0.3, Z - 0.03, Z + 0.02, 0.02)], "ink")
    m.part("side", twin=True, copies=BACK, share=0.95)
    deep, out = X - 0.2, X - 0.08
    wave, step = [(0.72, out), (0.78, deep)], 0.49
    for k in range(4):
        z = 0.82 + k * step
        wave += [(z, deep), (z + 0.08, out), (z + 0.28, out), (z + 0.36, deep)]
    wave += [(Z - 0.28, deep), (Z - 0.28, deep - 0.1), (0.0, deep - 0.1), (0.0, out)]
    m.add(sh.prism(wave, 0.26, Y - 0.24, "y"), coat)
    # The plate of the middle, with its band and its figure.
    m.add(cube(out - 0.02, X - 0.03, 0.3, Y - 0.28, 0, 0.7, 0.02), band)
    m.add(mark(X - 0.045), coat)
    m.glow(cube(X - 0.05, X - 0.015, Y - 0.62, Y - 0.52, 0, 0.45, 0), CYAN)
    m.part("top", twin=True, copies=BACK, share=0.7)
    m.add(cube(0, X - 0.2, Y - 0.16, Y - 0.07, 0, Z - 0.2, 0.02), coat)
    m.add([cube(0, X - 0.3, Y - 0.08, Y - 0.02, z, z + 0.3, 0.02) for z in (0.3, 0.95, 1.6, 2.25)], coat)
    m.part("door", twin=True, copies=BACK, share=0.95)
    m.add(cube(0.02, X - 0.28, 0.26, Y - 0.24, Z - 0.22, Z - 0.12, 0.02), coat)
    m.add(cube(0.16, X - 0.42, 1.7, Y - 0.42, Z - 0.13, Z - 0.08, 0.02), band)
    m.add([sh.tube([(x, 0.3, Z - 0.05), (x, Y - 0.28, Z - 0.05)], 0.04, 8) for x in (0.1, 0.95)], "steel")
    m.add(cube(0.06, 0.5, 1.2, 1.36, Z - 0.1, Z - 0.02, 0.02), "gun")
    m.fine(lambda: bolts([(x, y, Z - 0.08) for x in (0.24, X - 0.5) for y in (1.78, Y - 0.5)], (0, 0, 1), 0.05), "gun")
    return m


def _on_side(points, x):
    """Half of a flat figure (z, y) on the side that looks at +x."""
    return side(points, x - 0.03, x + 0.025)


def _circle(x):
    whole = sh.lathe([(0.2, x - 0.03), (0.38, x - 0.03), (0.38, x + 0.025), (0.2, x + 0.025)], axis="x", around=24, at=(0, 1.45, 0))
    return whole & sh.box(9, 9, 2, at=(0, 0, 1))


def _arrow(x):
    return _on_side([(0.0, 1.2), (0.42, 0.8), (0.42, 1.25), (0.0, 1.75)], x)


def _bars(x):
    return [_on_side([(0, y), (0.4, y), (0.4, y + 0.2), (0, y + 0.2)], x) for y in (1.0, 1.35, 1.7)]


def box_teal(_only=()):
    return _container("teal", "cream", _circle)


def box_honey(_only=()):
    return _container("honey", "navy", _arrow)


def box_white(_only=()):
    return _container("white", "azure", _bars)


def lift(_only=()):
    """What takes a box up to a ship: two arms that fold over six wheels. 1.45 x 1.69 x 4.42."""
    m = Piece()
    m.part("base", twin=True, copies=BACK)
    m.add(cube(0, 0.56, 0.28, 0.52, 0, 2.14, 0.04), "azure")
    m.add(cube(0.34, 0.58, 0.24, 0.62, 0, 2.2, 0.03), "slate")
    m.add([sh.drum(0.28, 0.5, 0.72, axis="x", around=20, at=(0, 0.28, z)) for z in (0.72, 1.72)], "rubber")
    m.add([sh.drum(0.15, 0.68, 0.735, axis="x", around=14, at=(0, 0.28, z)) for z in (0.72, 1.72)], "azure")
    m.glow(cube(0, 0.26, 0.34, 0.46, 2.13, 2.17, 0), WARM)
    m.part("arm", twin=True, copies=BACK)
    m.add(side([(-1.8, 0.6), (-1.5, 0.6), (1.8, 1.32), (1.8, 1.48), (1.5, 1.48), (-1.8, 0.76)], 0.32, 0.46), "steel")
    m.part("plate", twin=True, copies=BACK)
    m.add(cube(0, 0.66, 1.46, 1.62, 0, 2.18, 0.03), "slate")
    m.add(cube(0.6, 0.73, 1.42, 1.69, 0, 2.21, 0.02), "white")
    m.fine(lambda: [cube(0, 0.58, 1.615, 1.64, z, z + 0.05, 0) for z in np.arange(0.1, 2.1, 0.2)], "gun")
    return m


def cart(_only=()):
    """A small one, with a bottle on each side of its tools. 1.21 x 1.69 x 0.90."""
    m = Piece()
    m.part("base", twin=True)
    m.add(cube(0, 0.58, 0.2, 0.34, -0.4, 0.34, 0.03), "azure")
    m.add([sh.drum(0.16, 0.44, 0.58, axis="x", around=16, at=(0, 0.16, z)) for z in (-0.26, 0.2)], "rubber")
    m.add(sh.tube([(0.52, 0.3, 0.38), (0.52, 1.5, 0.42), (0, 1.5, 0.42)], 0.035, 8), "steel")
    m.add(sh.lathe([(0, 0.34), (0.2, 0.34), (0.22, 0.38), (0.22, 1.36), (0.13, 1.5), (0.05, 1.52), (0.05, 1.69), (0, 1.69)], around=20, at=(0.36, 0, 0.0)), "white")
    m.add(sh.lathe([(0.2, 1.1), (0.23, 1.1), (0.23, 1.26), (0.2, 1.26)], around=20, at=(0.36, 0, 0.0)), "azure")
    m.add(cube(0, 0.14, 0.34, 1.2, -0.34, 0.3, 0.03), "azure")
    m.add(cube(0, 0.6, 0.72, 0.8, -0.27, 0.28, 0.02), "slate")
    return m
