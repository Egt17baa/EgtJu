"""The workshop of the dock, where robots are mended: what stands on its floor, what hangs from its ceiling and who works in it. What
is solid fills the box that stops who walks into it, whose size is that of its name here; its middle is at x = z = 0, and it stands on
y = 0."""
import numpy as np

from .. import shapes as sh
from ..model import again
from ..room_model import Piece, beam, bolts, cube, grid, half_of, hose, hull, panels, side, slant, slice_of
from . import stock

#: The pieces of this set, in the order in which they are made.
PIECES = ("rover", "table", "drawers", "crate", "drum", "bottles", "trolley", "lamp", "desk", "toolbox", "patient", "patient_head", "rail", "carriage", "upper", "fore", "hand")
CYAN, WHITE, WARM, AMBER, MINT = 0, 1, 2, 3, 4
#: The colors of this room, for what other rooms have too.
PAINTS = {"azure": "teal", "navy": "pine", "copper": "honey", "slate": "graphite"}


def _repainted(m):
    for part in m.parts.values():
        part.solids = [(solid, PAINTS.get(coat, coat)) for solid, coat in part.solids]
        if part.is_neon and part.order == CYAN:
            part.order = float(MINT)
    return m


def crate(_only=()):
    return _repainted(stock.crate())


def drum(_only=()):
    return _repainted(stock.drum())


def bottles(_only=()):
    return _repainted(stock.bottles())


def _wheel(at, r=0.46):
    """Of the rover, seen from its x."""
    tire = sh.lathe([(r * 0.58, -0.17), (r * 0.93, -0.17), (r, -0.1), (r, 0.1), (r * 0.93, 0.17), (r * 0.58, 0.17)], "x", 40, at)
    return tire, sh.lathe([(0, -0.15), (r * 0.6, -0.15), (r * 0.6, 0.15), (r * 0.5, 0.15), (r * 0.42, 0.08), (r * 0.16, 0.06), (r * 0.16, 0.13), (0, 0.13)], "x", 40, at)


def rover(_only=()):
    """What goes out to the hull, up on its stands, without one of its wheels: 2.69 x 2.44 x 5.80. Its front is at its z."""
    m = Piece()
    m.part("body")
    shell = [(-2.2, 0.95), (2.1, 0.95), (2.75, 1.05), (2.75, 1.25), (2.25, 1.42), (1.15, 1.55), (0.45, 2.38), (-1.0, 2.44), (-1.35, 2.3), (-1.55, 1.62), (-2.75, 1.62), (-2.75, 1.0)]
    m.add(side(shell, -0.86, 0.86, 0.05), "white")
    m.part("cabin", twin=True)
    m.add(hull([(0.80, 1.62, 1.14), (-0.0, 1.62, 1.14), (0.0, 2.3, 0.56), (0.72, 2.3, 0.56), (0.80, 1.70, 1.2), (0.0, 1.70, 1.2), (0.0, 2.38, 0.62), (0.72, 2.38, 0.62)]), "glass")
    m.add(side([(-1.1, 1.66), (0.92, 1.66), (0.38, 2.26), (-0.95, 2.3)], 0.84, 0.89, 0.06), "glass")
    m.add(side([(-0.12, 1.5), (-0.02, 1.5), (-0.02, 2.4), (-0.12, 2.4)], 0.84, 0.92), "white")
    m.add(side([(-2.0, 1.02), (1.9, 1.02), (1.9, 1.4), (1.0, 1.5), (-2.0, 1.5)], 0.85, 0.93, 0.05), "honey")
    m.fine(lambda: [cube(0.86, 0.945, 1.05, 1.47, z, z + 0.025, 0) for z in (-1.1, 0.05, 1.0)], "graphite")
    # Its motor, open: it is what the arm mends.
    m.add(side([(1.28, 1.5), (2.02, 1.42), (2.02, 1.485), (1.28, 1.575)], 0.0, 0.56, 0.02), "graphite")
    for z in (1.42, 1.64, 1.86):
        m.add(sh.tube([(0.0, 1.55 - (z - 1.42) * 0.1, z), (0.42, 1.55 - (z - 1.42) * 0.1, z)], 0.07, 14), "honey")
    m.fine(lambda: [cube(0.0, 0.55, 2.36, 2.40, 0.34, 0.40, 0), cube(0.62, 0.64, 1.5, 1.51, 1.2, 2.1, 0)], "graphite")
    m.add(cube(0.0, 0.66, 2.38, 2.46, 0.18, 0.32, 0.02), "graphite")
    m.glow(cube(0.06, 0.6, 2.395, 2.445, 0.31, 0.33, 0), WHITE)
    m.add(cube(0.0, 0.9, 1.62, 1.72, -2.7, -1.6), "pine")
    m.add([cube(0.3, 0.8, 1.7, 2.05, -2.5, -1.75, 0.05)], "teal")
    m.glow(cube(0.45, 0.78, 1.12, 1.22, 2.72, 2.77, 0), WHITE)
    m.part("under", twin=True)
    m.add(cube(0, 0.7, 0.7, 0.96, -2.3, 2.2, 0.04), "graphite")
    for z in (-1.9, 0.0, 1.9):
        m.add(sh.tube([(0.5, 0.78, z), (1.1, 0.62, z)], 0.09, 14), "steel")
        m.add(side([(z - 0.62, 1.05), (z - 0.45, 1.25), (z + 0.45, 1.25), (z + 0.62, 1.05), (z + 0.5, 1.0), (z - 0.5, 1.0)], 0.9, 1.3, 0.03), "white")
    # The stands that hold it up.
    for z in (-1.0, 1.0):
        m.add(side([(z - 0.3, 0.0), (z + 0.3, 0.0), (z + 0.1, 0.7), (z - 0.1, 0.7)], 0.45, 0.62), "honey")
    # Five wheels, that are the same one: the one in the middle of the side of the room is being mended.
    m.part("wheel", copies=(again(move=(0, 0, 3.8)), again(turn=("y", 180)), again(turn=("y", 180), move=(0, 0, -1.9)), again(turn=("y", 180), move=(0, 0, -3.8))))
    tire, hub = _wheel((1.13, 0.55, -1.9))
    m.add(tire, "rubber")
    m.add(hub, "pearl")
    # The side that looks at the room has its motor in sight where the other wheel goes.
    m.part("motor")
    m.add(sh.lathe([(0, -0.2), (0.2, -0.2), (0.24, -0.12), (0.24, 0.12), (0.14, 0.2), (0, 0.2)], "x", 24, (1.0, 0.62, 0.0)), "honey")
    return m


def table(_only=()):
    """Where they are mended: 1.67 x 1.07 x 2.91."""
    m = Piece()
    m.part("table", twin=True, copies=stock.BACK)
    m.add(cube(0, 0.83, 0.86, 1.02, 0, 1.45, 0.05), "white")
    m.add(cube(0, 0.74, 1.02, 1.065, 0, 1.36, 0.03), "graphite")
    m.add(cube(0.0, 0.5, 0.1, 0.86, 0, 0.7, 0.05), "teal")
    m.add(cube(0.0, 0.7, 0.0, 0.1, 0, 1.1, 0.03), "graphite")
    m.add(cube(0.1, 0.16, 0.1, 0.86, 1.0, 1.1, 0.02), "steel")
    m.add(cube(0.5, 0.53, 0.25, 0.7, 0.1, 0.55, 0.02), "honey")
    m.glow(cube(0.825, 0.85, 0.91, 0.95, 0, 1.3, 0), MINT)
    return m


def patient(_only=()):
    """Who is being mended: a robot of the station, sitting on the table and held by its back, with its chest open and an arm beside it.
    It looks at its z; its neck is at 0.62."""
    m = Piece()
    m.part("chest", twin=True, share=1.3)
    m.add(hull([(0, 0.02, -0.17), (0.2, 0.02, -0.17), (0.2, 0.02, 0.14), (0, 0.02, 0.14), (0, 0.5, -0.2), (0.36, 0.5, -0.2), (0.36, 0.5, 0.17), (0, 0.5, 0.17)]), "white")
    m.add(hull([(0, 0.5, -0.2), (0.36, 0.5, -0.2), (0.36, 0.5, 0.17), (0, 0.5, 0.17), (0, 0.6, -0.12), (0.2, 0.6, -0.12), (0.2, 0.6, 0.1), (0, 0.6, 0.1)]), "honey")
    m.add(cube(0, 0.15, 0.18, 0.46, 0.13, 0.172, 0.02), "graphite")
    m.add(cube(0.17, 0.3, 0.2, 0.46, 0.2, 0.225, 0.02).turn("y", 35, (0.17, 0, 0.17)), "white")
    m.glow(cube(0.0, 0.05, 0.27, 0.37, 0.17, 0.185, 0), MINT)
    m.add(sh.ball(0.12, (0.4, 0.43, 0), around=24), "gun")
    m.add(sh.tube([(0, 0.55, 0), (0, 0.66, 0)], 0.06, 14), "gun")
    m.add(cube(0, 0.24, 0.0, 0.05, -0.32, 0.24, 0.02), "graphite")
    m.add(cube(0, 0.05, 0.0, 0.5, -0.3, -0.19, 0.02), "teal")
    m.part("arms", share=1.3)
    m.add(hose([(0.1, 0.35, 0.16), (0.16, 0.3, 0.34), (0.35, 0.1, 0.42), (0.6, 0.03, 0.3)], 0.022, 10, 8), "honey")
    m.add(hose([(-0.08, 0.28, 0.16), (-0.1, 0.2, 0.36), (-0.3, 0.05, 0.42), (-0.5, 0.03, 0.3)], 0.022, 10, 8), "rubber")
    # The one that it has, resting on the table; the other one, still loose.
    m.add(sh.tube([(0.42, 0.42, 0), (0.5, 0.18, 0.06)], 0.075, 18), "white")
    m.add(sh.tube([(0.5, 0.18, 0.06), (0.4, 0.07, 0.32)], 0.06, 16), "gun")
    m.add(cube(0.3, 0.46, 0.0, 0.1, 0.3, 0.46, 0.03), "graphite")
    m.add(sh.tube([(-0.72, 0.1, -0.28), (-0.68, 0.1, 0.05)], 0.09, 18), "white")
    m.add(sh.tube([(-0.68, 0.09, 0.05), (-0.64, 0.08, 0.34)], 0.065, 16), "gun")
    m.add(sh.ball(0.1, (-0.68, 0.1, 0.06), around=20), "honey")
    m.add(cube(-0.71, -0.56, 0.02, 0.14, 0.33, 0.49, 0.03), "graphite")
    return m


def patient_head(_only=()):
    """Its neck is at the origin, and it looks at its z."""
    m = Piece()
    m.part("head", twin=True, share=1.6)
    m.add(half_of(sh.lathe([(0, 0.0), (0.12, 0.0), (0.22, 0.08), (0.25, 0.2), (0.2, 0.33), (0.1, 0.38), (0, 0.39)], around=28)), "white")
    m.add(half_of(sh.prism([(-0.19, 0.1), (0.19, 0.1), (0.17, 0.26), (-0.17, 0.26)], 0.1, 0.262, "z", 0.06)), "glass")
    m.add(half_of(sh.lathe([(0.24, 0.27), (0.25, 0.27), (0.235, 0.31), (0.2, 0.31)], around=28)), "teal")
    m.add(sh.tube([(0.24, 0.18, 0), (0.29, 0.18, 0)], 0.075, 18), "honey")
    m.glow(sh.prism([(0.05, 0.16), (0.12, 0.16), (0.12, 0.21), (0.05, 0.21)], 0.25, 0.272, "z"), MINT)
    return m


def drawers(_only=()):
    """1.20 x 0.92 x 2.49. Its drawers look at its x, on both sides."""
    m = Piece()
    m.part("chest", twin=True)
    m.add(cube(0, 0.54, 0.1, 0.84, -1.2, 1.2, 0.03), "teal")
    m.add(cube(0, 0.60, 0.84, 0.917, -1.243, 1.243, 0.03), "white")
    m.add(cube(0, 0.5, 0.0, 0.1, -1.15, 1.15, 0.02), "graphite")
    for k, z in enumerate((-1.14, -0.37, 0.40)):
        for y0, y1 in ((0.14, 0.44), (0.46, 0.63), (0.65, 0.81)):
            m.fine(lambda: cube(0.53, 0.575, y0, y1, z, z + 0.74, 0.02), "honey" if (k, y0) == (1, 0.46) else "white")
            m.fine(lambda: cube(0.57, 0.6, y1 - 0.07, y1 - 0.035, z + 0.2, z + 0.54, 0.01), "steel")
    return m


def trolley(_only=()):
    """It carries the parts that are ready: 1.21 x 1.69 x 0.90."""
    m = Piece()
    m.part("frame", twin=True)
    for z in (-0.4, 0.4):
        m.add(sh.tube([(0.56, 0.1, z), (0.56, 1.66, z)], 0.032, 12), "steel")
        m.add(sh.lathe([(0, -0.03), (0.09, -0.03), (0.09, 0.03), (0, 0.03)], "x", 20, (0.5, 0.09, z)), "rubber")
    for y in (0.22, 0.85, 1.45):
        m.add(cube(0, 0.58, y, y + 0.05, -0.43, 0.43, 0.02), "teal" if y < 1.4 else "white")
    m.part("loads", share=1.3)
    m.add(sh.tube([(-0.35, 0.42, -0.25), (-0.32, 0.42, 0.3)], 0.13, 20), "white")
    m.add(sh.ball(0.15, (-0.32, 0.43, 0.3), around=24), "honey")
    m.add(cube(0.05, 0.48, 0.27, 0.62, -0.3, 0.3, 0.06), "pearl")
    m.add([sh.lathe([(0, 0.9), (0.14, 0.9), (0.2, 1.0), (0.2, 1.1), (0.12, 1.22), (0, 1.24)], around=24, at=(x, 0, 0.05)) for x in (-0.33, 0.1)], "white")
    m.add([cube(x - 0.1, x + 0.1, 1.03, 1.12, 0.2, 0.26, 0.02) for x in (-0.33, 0.1)], "glass")
    m.add(cube(0.33, 0.52, 0.9, 1.2, -0.3, 0.2, 0.03), "honey")
    return m


def lamp(_only=()):
    """A lamp of work, low: 0.85 x 1.16 x 0.98. It looks at its z."""
    m = Piece()
    m.part("lamp", twin=True, share=1.2)
    m.add(sh.tube([(0, 0.7, 0), (0.4, 0.02, -0.42)], 0.03, 10), "steel")
    m.add(sh.tube([(0, 0.7, 0), (0, 0.02, 0.45)], 0.03, 10), "steel")
    m.add(half_of(sh.lathe([(0, 0.6), (0.06, 0.6), (0.06, 0.86), (0, 0.86)], around=16)), "graphite")
    m.add(side([(-0.1, 0.86), (0.1, 0.8), (0.2, 1.1), (0.0, 1.16)], 0, 0.36, 0.02), "honey")
    m.glow(side([(0.11, 0.84), (0.14, 0.83), (0.21, 1.06), (0.18, 1.07)], 0.0, 0.31), WHITE)
    return m


def desk(_only=()):
    """What watches over who is in the cradle: 0.74 x 1.59 x 0.56. Its screen looks at its z."""
    m = Piece()
    m.part("desk", twin=True, share=1.3)
    m.add(cube(0, 0.32, 0, 0.1, -0.26, 0.26, 0.03), "graphite")
    m.add(side([(-0.22, 0.1), (0.1, 0.1), (0.05, 0.9), (-0.2, 0.9)], 0, 0.22), "white")
    m.add(side([(-0.26, 0.88), (0.28, 0.88), (0.28, 0.94), (-0.14, 1.06), (-0.26, 1.06)], 0, 0.37, 0.02), "teal")
    m.add(side([(-0.18, 1.02), (-0.12, 1.02), (-0.16, 1.58), (-0.24, 1.58)], 0, 0.35, 0.02), "graphite")
    m.glow(side([(-0.125, 1.1), (-0.115, 1.1), (-0.155, 1.53), (-0.165, 1.53)], 0, 0.31), MINT)
    m.fine(lambda: [cube(x, x + 0.06, 0.96, 0.995, z, z + 0.05, 0.01) for x in (0.05, 0.14, 0.23) for z in (0.08, 0.17)], "honey")
    return m


def toolbox(_only=()):
    """1.50 x 0.73 x 0.75."""
    m = Piece()
    m.part("box", twin=True, share=1.2)
    m.add(cube(0, 0.72, 0.06, 0.46, -0.34, 0.34, 0.04), "honey")
    m.add(cube(0, 0.75, 0.48, 0.70, -0.376, 0.376, 0.06), "white")
    m.add(cube(0, 0.7, 0.44, 0.5, -0.33, 0.33, 0), "graphite")
    m.add(cube(0.5, 0.62, 0.0, 0.5, -0.36, 0.36, 0.02), "graphite")
    m.add(cube(0.1, 0.24, 0.38, 0.56, 0.33, 0.37, 0.02), "gun")
    m.add(sh.tube([(0, 0.715, 0), (0.3, 0.715, 0)], 0.02, 8), "steel")
    return m


def rail(_only=()):
    """What the arm hangs from, 2.5 metres of it along z: its top is at y = 0."""
    m = Piece()
    m.part("rail", twin=True)
    m.add(cube(0, 0.28, -0.07, 0.0, -1.25, 1.25, 0), "graphite")
    m.add(cube(0.2, 0.3, -0.26, -0.04, -1.25, 1.25, 0), "white")
    m.add(cube(0.0, 0.06, -0.14, -0.07, -1.25, 1.25, 0), "honey")
    return m


def carriage(_only=()):
    """It goes along the rail. What it holds turns around the origin, that is half a metre under the rail."""
    m = Piece()
    m.part("body", twin=True)
    m.add(cube(0, 0.42, 0.14, 0.42, -0.55, 0.55, 0.07), "white")
    m.add(cube(0.4, 0.45, 0.2, 0.36, -0.4, 0.4, 0.02), "teal")
    m.add(cube(0.12, 0.2, 0.4, 0.52, -0.45, 0.45, 0.02), "gun")
    m.add(half_of(sh.lathe([(0, -0.02), (0.24, -0.02), (0.3, 0.05), (0.3, 0.16), (0, 0.16)], around=32)), "graphite")
    m.glow(cube(0, 0.2, 0.26, 0.31, 0.545, 0.56, 0), MINT)
    return m


def _bone(m, long, r, coat, band):
    """From the origin, where its joint is, down along -y."""
    m.part("bone", twin=True, share=0.9)
    m.add(half_of(sh.lathe([(0, 0.0), (r, 0.0), (r * 1.08, -0.3), (r * 0.8, -long + 0.25), (r * 0.8, -long), (0, -long)], around=24)), coat)
    m.add(half_of(sh.lathe([(r * 0.9, -0.55), (r * 1.1, -0.55), (r * 1.1, -0.72), (r * 0.9, -0.72)], around=24)), band)
    m.add(sh.lathe([(0, 0.0), (r * 1.35, 0.0), (r * 1.35, r * 1.1), (r * 1.1, r * 1.35), (0, r * 1.35)], "x", 28), "graphite")
    m.add(sh.lathe([(0, r * 1.3), (r * 0.7, r * 1.3), (r * 0.7, r * 1.45), (0, r * 1.45)], "x", 20), "steel")
    m.add(hose([(0.04, -0.1, r * 1.1), (0.05, -0.5, r * 1.8), (0.05, -long + 0.5, r * 1.6), (0.03, -long + 0.1, r * 0.9)], 0.03, 8, 8), "rubber")


def upper(_only=()):
    """2 metres to the elbow."""
    m = Piece()
    _bone(m, 2.0, 0.19, "white", "honey")
    return m


def fore(_only=()):
    """1.9 metres to the wrist."""
    m = Piece()
    _bone(m, 1.9, 0.15, "white", "teal")
    return m


def hand(_only=()):
    """Its lamp and its tool: it looks at -y, and ends at 0.55."""
    m = Piece()
    m.part("hand", twin=True, share=1.3)
    m.add(half_of(sh.lathe([(0, 0.1), (0.13, 0.1), (0.16, 0.0), (0.16, -0.12), (0.3, -0.24), (0.3, -0.32), (0, -0.32)], around=28)), "honey")
    m.add(half_of(sh.lathe([(0, -0.3), (0.05, -0.3), (0.05, -0.45), (0.015, -0.55), (0, -0.55)], around=14)), "steel")
    m.glow(half_of(sh.lathe([(0.12, -0.325), (0.27, -0.325), (0.27, -0.335), (0.12, -0.335)], around=28)), WARM)
    return m
