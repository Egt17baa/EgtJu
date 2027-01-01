"""The walls of the reactor: three bays, each one of twenty degrees, the ribs between them that hold the dome, and the dome. Of each
one, x goes along the wall, z comes out of it and y is the height; the wall is at z = 0, 31 metres from the middle of the room.

What they are for: to take away the heat of the core. Its coolant goes up by the tanks, through the radiators and back to the pumps
by the two great pipes that go round the room, under the gallery from which it is looked after."""
import numpy as np

from .. import shapes as sh
from ..model import again
from ..room_model import Piece, bands, bolts, cube, grid, half_of, hull, panels, side, slant

#: The pieces of this set, in the order in which they are made.
PIECES = ("radiator", "tank", "control", "foot", "gallery", "rib", "dome", "keel")
#: From where each piece is seen, in metres: what is not seen from there is left out.
_FRONT = ((-9, 1.5, 9), (0, 2, 14), (9, 1.5, 9), (-7, 9, 8), (0, 16, 14), (7, 9, 8))
SEEN = {"radiator": _FRONT, "tank": _FRONT, "control": _FRONT, "foot": _FRONT, "gallery": (*_FRONT, (-9, 6.5, 3), (9, 6.5, 3)),
        "rib": ((-8, 2, 4), (8, 2, 4), (0, 2, 14), (-8, 10, 6), (8, 10, 6), (-3, 12, 12), (3, 12, 12)),
        "dome": ((0, 2, -20), (0, 2, 0), (0, 2, 20), (-15, 3, 8), (15, 3, 8)), "keel": ((0, 2, -20), (0, 2, 0), (0, 2, 20), (-15, 3, 8), (15, 3, 8))}
#: Half of a bay at the wall, and how high it is.
HALF, HIGH = 5.5, 15.2
#: The lamps of assetlib/kits.py.
CYAN, WHITE, WARM, AMBER = 0, 1, 2, 3
GALLERY = 5.0


def gallery(_only=()):
    """Where people walk, over the two pipes: in front of any of the bays."""
    m = Piece()
    m.part("gallery", twin=True, share=0.9)
    m.add(cube(0, HALF, GALLERY - 0.16, GALLERY, 0.05, 2.3, 0.02), "slate")
    m.add(cube(0, HALF, GALLERY - 0.34, GALLERY + 0.10, 2.3, 2.4, 0.02), "plate")
    for x in (3.7,):
        m.add(side([(0, GALLERY - 0.16), (0, 2.7), (0.35, 2.7), (2.3, GALLERY - 0.5), (2.3, GALLERY - 0.16)], x - 0.1, x + 0.1), "navy")
    # The balustrade, that goes in front of the tanks.
    for x in (0.92, 2.75, 4.58):
        m.add(cube(x - 0.04, x + 0.04, GALLERY, GALLERY + 1.02, 2.27, 2.35, 0), "gun")
    m.add(sh.tube([(0, GALLERY + 1.05, 2.31), (HALF, GALLERY + 1.05, 2.31)], 0.055, 12), "steel")
    m.add(sh.tube([(0, GALLERY + 0.56, 2.31), (HALF, GALLERY + 0.56, 2.31)], 0.03, 8), "steel")
    m.part("pipes", twin=True, share=0.9)
    for y, z, r, coat in ((3.35, 0.95, 0.44, "azure"), (4.28, 1.1, 0.30, "copper")):
        way = [(0, y, z), (HALF, y, z)]
        m.add(sh.tube(way, r, 24), coat)
        m.fine(lambda: bands(way, r, 1.83, 0.16, 0.035), "gun")
    return m


def foot(_only=()):
    """The bottom of any of the walls: plates, a channel for the cables and a line of light."""
    m = Piece()
    m.part("foot", twin=True, share=1.2)
    m.add(panels((0, 1.83, 3.66, HALF), (0.45, 2.55), 0.0, 0.16), "plate")
    m.add(side([(0, 0), (0.55, 0), (0.55, 0.28), (0.3, 0.45), (0, 0.45)], 0, HALF), "slate")
    m.fine(lambda: bolts(grid((0.15, 1.68, 1.98, 3.51, 3.81, 5.3), (0.6, 2.4), 0.16), (0, 0, 1)), "gun")
    m.fine(lambda: [cube(x, x + 0.9, 1.0, 1.05 + 0.03, 0.15, 0.18, 0) for x in (0.45, 2.3, 4.1)], "azure")
    m.glow(cube(0, HALF, 2.60, 2.68, 0.06, 0.14, 0), CYAN)
    return m


def radiator(_only=()):
    """Tall fins between two headers."""
    m = Piece()
    m.part("frame", twin=True, share=0.85)
    m.add(panels((4.25, HALF), (2.7, 5.4, 8.1, 10.8, 13.4), -0.1, 0.45), "plate")
    m.add(panels((0, 1.4, 2.8, HALF), (13.4, HIGH), -0.1, 0.45), "plate")
    m.add(slant([(3.6, 13.4), (4.25, 12.6), (4.25, 13.4)], -0.1, 0.45), "plate")
    m.add(cube(0, 4.25, 2.7, 13.4, -1.0, -0.9, 0), "navy")
    m.fine(lambda: bolts(grid((4.45, 5.3), (5.65, 7.85, 8.35, 10.55, 11.05, 13.1), 0.45), (0, 0, 1)), "gun")
    m.add(cube(4.55, 5.2, 6.0, 7.6, 0.45, 0.56), "azure")
    m.glow(cube(4.83, 4.92, 8.6, 12.9, 0.44, 0.49, 0), CYAN)
    m.part("headers", twin=True)
    m.add(sh.tube([(0, 12.55, -0.1), (4.2, 12.55, -0.1)], 0.52, 28), "azure")
    m.add(sh.tube([(0, 5.75, -0.1), (4.2, 5.75, -0.1)], 0.42, 28), "azure")
    m.fine(lambda: bands([(0, 12.55, -0.1), (4.2, 12.55, -0.1)], 0.52, 1.4, 0.18, 0.05) + bands([(0, 5.75, -0.1), (4.2, 5.75, -0.1)], 0.42, 1.4, 0.18, 0.05), "gun")
    m.part("fin", twin=True, copies=[again(move=(0.58 * k, 0, 0)) for k in range(1, 7)], share=0.9)
    m.add(cube(0.24, 0.34, 6.0, 12.3, -0.9, 0.12, 0.02), "pearl")
    m.add(sh.tube([(0.29, 6.0, 0.16), (0.29, 12.3, 0.16)], 0.075, 12), "copper")
    return m


def tank(_only=()):
    """An alcove with a column of coolant: the liquid itself is of the game, that moves it. Its glass is 1.9 metres wide to each side."""
    m = Piece()
    m.part("frame", twin=True, share=0.85)
    m.add(panels((3.3, 4.4, HALF), (2.7, 5.4, 8.1, 10.8, HIGH), -0.1, 0.4), "plate")
    m.add(panels((0, 1.65, 3.3), (13.6, HIGH), -0.1, 0.4), "plate")
    m.add(slant([(2.2, 13.6), (3.3, 12.5), (3.3, 13.6)], -0.1, 0.4), "plate")
    m.add(side([(-1.9, 2.7), (-1.8, 2.7), (-1.8, 13.6), (-1.9, 13.6)], 0, 2.2), "navy")
    m.add(slant([(3.4, 2.7), (3.4, 13.6), (3.3, 13.6), (3.3, 2.7)], -1.2, 0.0), "navy")
    m.add(sh.prism([(-1.9, 2.1), (-1.15, 3.35), (-1.25, 3.42), (-2.0, 2.15)], 2.7, 13.6, "y"), "navy")
    m.fine(lambda: bolts(grid((3.5, 4.2, 4.6, 5.3), (5.65, 7.85, 8.35, 10.55, 11.05, 14.9), 0.4), (0, 0, 1)), "gun")
    m.add(cube(4.6, 5.25, 8.6, 10.3, 0.4, 0.5), "azure")
    m.glow(cube(3.42, 3.50, 5.7, 13.0, 0.39, 0.44, 0), CYAN)
    m.part("caps", twin=True, share=0.9)
    at = (0, 0, 0.1)
    m.add(half_of(sh.lathe([(0, 2.7), (2.15, 2.7), (2.3, 2.85), (2.3, 3.5), (2.05, 3.8), (2.05, 4.3), (0, 4.3)], around=48, at=at)), "white")
    m.add(half_of(sh.lathe([(0, 12.0), (2.05, 12.0), (2.05, 12.5), (2.3, 12.8), (2.3, 13.6), (0, 13.6)], around=48, at=at)), "white")
    for y in (4.15, 12.0):
        m.add(half_of(sh.lathe([(1.9, y), (2.16, y), (2.16, y + 0.26), (1.9, y + 0.26)], around=48, at=at)), "copper")
    # What holds the glass.
    m.part("hoop", twin=True, share=0.8)
    for y in (6.9, 9.5):
        m.add(half_of(sh.lathe([(1.93, y), (2.1, y), (2.1, y + 0.22), (1.93, y + 0.22)], around=48, at=at)), "gun")
    for degrees in (38, 90):
        x, z = 2.0 * np.sin(np.radians(degrees)), 2.0 * np.cos(np.radians(degrees)) + 0.1
        m.add(sh.tube([(x, 4.3, z), (x, 12.0, z)], 0.075, 12), "gun")
    return m


def control(_only=()):
    """The room from which the reactor is watched: its windows are warm, for there is somebody behind them."""
    m = Piece()
    m.part("frame", twin=True, share=0.85)
    m.add(panels((3.9, HALF), (2.7, 5.3, 9.0, 12.2, HIGH), -0.1, 0.5), "plate")
    m.add(panels((0, 1.95, 3.9), (9.0, 9.9), -0.1, 0.5), "plate")
    m.add(panels((0, 1.95, 3.9), (13.9, HIGH), -0.1, 0.5), "plate")
    m.add(panels((0, 1.3, 2.6, 3.9), (2.7, 5.3), -0.1, 0.1), "plate")
    m.add(slant([(3.2, 9.0), (3.9, 8.3), (3.9, 9.0)], -0.1, 0.5), "plate")
    m.fine(lambda: bolts(grid((4.05, 5.3), (5.55, 8.75, 9.25, 11.95, 12.45, 14.95), 0.5), (0, 0, 1)), "gun")
    m.fine(lambda: [cube(4.3, 5.2, y, y + 0.07, 0.49, 0.53, 0) for y in np.arange(12.7, 14.6, 0.19)], "slate")
    # Behind the display, that is of the game.
    m.add(cube(0, 3.9, 9.9, 13.9, -0.6, -0.5, 0), "slate")
    m.part("room", twin=True, share=0.9)
    m.add(cube(0, 3.9, 5.0, 9.0, -1.9, -1.8, 0), "white")
    m.add(cube(0, 3.9, 8.9, 9.0, -1.8, 0.0, 0), "white")
    m.add(cube(3.8, 3.9, 5.0, 9.0, -1.8, 0.0, 0), "white")
    m.glow(cube(0.3, 3.4, 8.82, 8.9, -1.1, -0.8, 0), WARM)
    m.add(side([(-0.75, 5.0), (-0.2, 5.0), (-0.1, 6.05), (-0.8, 6.3)], 0.2, 3.4), "slate")
    m.add(cube(0.5, 1.5, 6.5, 7.15, -1.75, -1.68, 0), "glass")
    m.add(cube(2.0, 3.3, 5.2, 7.3, -1.78, -1.4), "azure")
    m.glow([cube(0.58, 1.42, 6.58, 7.07, -1.69, -1.66, 0), cube(2.2, 2.35, 6.6, 7.0, -1.41, -1.38, 0)], CYAN)
    m.part("mullion", twin=True)
    m.add(cube(0, 3.9, 5.95, 6.15, 0.05, 0.3), "navy")
    m.add(cube(0, 3.9, 8.55, 8.75, 0.05, 0.3), "navy")
    for x in (1.95, 3.8):
        m.add(cube(x - 0.09, x + 0.09, 6.1, 8.6, 0.05, 0.3), "navy")
    m.glow(cube(4.66, 4.76, 5.8, 8.6, 0.49, 0.54, 0), CYAN)
    return m


def rib(_only=()):
    """Between two bays: it carries the dome. Its back is at z = 0 and it is 1.9 metres wide."""
    m = Piece()
    m.part("foot", twin=True)
    m.add(sh.prism([(0, 0), (2.9, 0), (2.9, 0.75), (2.5, 1.25), (0, 1.25)], 0, 1.5, "y"), "slate")
    m.fine(lambda: bolts([(0.3, y, 2.9) for y in (0.3, 1.2)] + [(0.6, y, 2.9) for y in (0.3, 1.2)], (0, 0, 1), 0.07), "steel")
    m.part("body", twin=True)
    outline = [(0, 0), (2.35, 0), (2.35, 0.42), (2.0, 0.8), (0, 0.95)]
    m.add(sh.prism(outline, 1.5, 9.2, "y"), "white")
    m.add(side([(0, 9.2), (2.35, 9.2), (2.35, 11.6), (3.3, 14.2), (4.4, 15.9), (3.1, 17.2), (0, 15.2)], 0, 0.55), "white")
    m.add(side([(0, 9.2), (1.9, 9.2), (1.9, 11.8), (2.8, 14.2), (3.8, 15.9), (2.9, 16.9), (0, 15.2)], 0.55, 0.95), "plate")
    m.fine(lambda: [cube(0.44, 0.97, y, y + 0.05, 0.2, 2.5, 0) for y in (4.1, 6.7)], "gun")
    m.add(cube(0, 0.46, 1.9, 3.1, 2.3, 2.46), "azure")
    m.add(cube(0, 0.5, 9.0, 9.4, 0, 2.48), "gun")
    m.add(cube(0.0, 0.34, 3.5, 3.9, 2.3, 2.44), "slate")
    m.glow(cube(0, 0.10, 4.4, 8.7, 2.33, 2.39, 0), CYAN)
    # A joint for what it holds, with the piston that gives way with the heat.
    m.part("joint", twin=True, share=0.9)
    m.add(sh.tube([(0, 11.7, 2.35), (0.62, 11.7, 2.35)], 0.52, 28), "gun")
    m.add(sh.tube([(0.62, 11.7, 2.35), (0.72, 11.7, 2.35)], 0.34, 24), "copper")
    m.add(sh.tube([(0.78, 9.6, 2.2), (0.78, 10.9, 2.55)], 0.16, 16), "azure")
    m.add(sh.tube([(0.78, 10.9, 2.55), (0.78, 13.2, 3.1)], 0.09, 12), "steel")
    return m


def _dome_line(t):
    """How far from the middle of the room and how high the dome is: t from 0, at the walls, to 1."""
    a = np.radians(90.0 * t)
    return 4.5 + 26.0 * np.cos(a) ** 0.9, 15.2 + 8.6 * np.sin(a)


def dome(_only=()):
    """Twenty degrees of it. Its z is how far from the middle of the room."""
    m = Piece()
    stops = [_dome_line(t) for t in np.linspace(0.02, 0.985, 8)]
    m.part("skin", twin=True, share=0.42)
    wide = np.tan(np.radians(10.0))
    for k, ((r0, y0), (r1, y1)) in enumerate(zip(stops, stops[1:])):
        for a, b, coat, up in (((0.0, 0.52, "slate", 0.0), (0.52, 1.0, "navy", 0.25)) if k % 2 else ((0.0, 0.52, "plate", 0.0), (0.52, 1.0, "navy", 0.25))):
            p = []
            for low in (0.0, 0.3):
                p += [(x * wide * r, y + low + up, r) for x, r, y in ((a, r0, y0), (b, r0, y0), (b, r1, y1), (a, r1, y1))]
            m.add(hull(p), coat)
    m.glow([hull([(x * wide * r, y + low, r) for low in (-0.03, 0.05) for x, r, y in ((0.0, stops[k][0], stops[k][1]), (0.10, stops[k][0], stops[k][1]), (0.10, stops[k + 1][0], stops[k + 1][1]), (0.0, stops[k + 1][0], stops[k + 1][1]))])
            for k in (1, 3)], WHITE)
    # The great lamp of the top.
    m.part("eye", twin=True, share=0.6)
    r, y = stops[-1]
    m.add(hull([(x * wide * d, h, d) for h in (y - 0.5, y + 0.6) for x, d in ((0, r + 0.5), (1, r + 0.5), (1, r - 0.5), (0, r - 0.5))]), "white")
    m.glow(hull([(x * wide * d, h, d) for h in (y - 0.2, y + 0.1) for x, d in ((0, r - 0.5), (1, r - 0.5), (1, 0.05), (0, 0.05))]), WHITE)
    return m


def keel(_only=()):
    """The rib of the dome: it goes on from the one of the wall. Its z is how far from the middle of the room."""
    m = Piece()
    m.part("beam", twin=True, share=0.6)
    stops = [_dome_line(t) for t in np.linspace(0.05, 0.97, 8)]
    for (r0, y0), (r1, y1) in zip(stops, stops[1:]):
        w0, w1 = 0.25 + 0.022 * r0, 0.25 + 0.022 * r1
        m.add(hull([(0, y0 - 1.0, r0), (w0, y0 - 1.0, r0), (w1, y1 - 1.0, r1), (0, y1 - 1.0, r1), (0, y0 + 0.4, r0), (w0, y0 + 0.4, r0), (w1, y1 + 0.4, r1), (0, y1 + 0.4, r1)]), "pearl")
    return m
