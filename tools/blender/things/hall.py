"""The hangar: its walls, in bays of eleven metres between two ribs, the ribs that carry it and its roof. In the pieces of the wall
x goes along it, z comes out of it and y is the height; the wall is at z = 0 and what stands at its foot comes 2.5 metres out.

What they are for: the ships come in, and here they are mended. So at the foot there are the gates of the machines, the workshop of
the engines, the stores of the propellant and the batteries; over them, the gallery, the numbers of the gates and the air."""
import numpy as np

from .. import shapes as sh
from ..model import again
from ..room_model import Piece, bands, bolts, cube, grid, half_of, hull, panels, side, slant

#: The pieces of this set, in the order in which they are made.
PIECES = ("gate", "shop", "stores", "power", "gallery", "plate", "vents", "slope", "rib", "roof", "trunk")
#: From where each piece is seen, in metres: what is not seen from there is left out.
_FRONT = ((-14, 1.5, 9), (0, 2, 24), (14, 1.5, 9), (0, 1.2, 7), (0, 7, 30), (-20, 3, 30), (20, 3, 30), (-9, 5, 8), (9, 5, 8))
SEEN = {"gate": _FRONT, "shop": _FRONT, "stores": _FRONT, "power": _FRONT, "plate": _FRONT, "vents": _FRONT,
        "gallery": (*_FRONT, (0, 12, 40)), "slope": (*_FRONT, (-16, 2, 46), (16, 2, 46)),
        "rib": ((0, 2, -30), (0, 2, 30), (0, 2, -4), (0, 2, 4), (-22, 2, -6), (-22, 2, 6), (22, 2, 6), (22, 2, -6), (-15, 6, 14), (15, 6, 14), (-15, 6, -14), (15, 6, -14)),
        "roof": ((0, 2, -30), (0, 2, 30), (0, 2, 0), (-22, 2, -12), (-22, 2, 12), (22, 2, 12), (22, 2, -12)),
        "trunk": ((0, 2, -30), (0, 2, 30), (0, 2, 0), (-22, 2, -12), (-22, 2, 12), (22, 2, 12), (22, 2, -12))}
#: Half of what is seen of a bay between two ribs, and half of a bay.
HALF, BAY = 4.6, 5.5
DEEP, GALLERY, TOP, BEND = 2.5, 5.7, 5.88, 12.0
#: Of the hall: half of its width, where its slope ends, and how high it is.
WALL, FLAT, CEILING = 29.0, 20.0, 21.0
CYAN, WHITE, WARM, AMBER = 0, 1, 2, 3


def _stripes(x0, x1, y0, y1, z, wide=0.34, lean=0.3, over=0.012):
    """Dark stripes that lean, painted on a guard that looks at +Z."""
    made = []
    for x in np.arange(x0, x1, wide * 2):
        b = min(x + wide, x1)
        made.append(slant([(x, y0), (b, y0), (min(b + lean, x1), y1), (min(x + lean, x1), y1)], z - 0.02, z + over))
    return made


def _mouth(m, half, low, high, cut, back, coat="wall"):
    """What closes the bay around an opening: x to the right, half of it."""
    front = DEEP
    m.add(slant([(half, low + cut), (HALF, low + cut), (HALF, GALLERY - 0.3), (0, GALLERY - 0.3), (0, high), (half - cut, high), (half, high - cut)], front - 0.5, front), coat)
    if low > 0:
        m.add(slant([(0, 0), (HALF, 0), (HALF, low + cut), (half, low + cut), (half - cut, low), (0, low)], front - 0.5, front), coat)
    # Its sides, up to what is behind.
    m.add(hull([(half, low + cut, back), (half, low + cut, front - 0.4), (half, high - cut, front - 0.4), (half, high - cut, back),
                (half + 0.3, low + cut, back), (half + 0.3, low + cut, front - 0.4), (half + 0.3, high - cut, front - 0.4), (half + 0.3, high - cut, back)]), "slate")
    m.add(hull([(half, high - cut, back), (half, high - cut, front - 0.4), (half - cut, high, front - 0.4), (half - cut, high, back),
                (half + 0.3, high - cut, back), (half + 0.3, high - cut, front - 0.4), (half - cut, high + 0.3, front - 0.4), (half - cut, high + 0.3, back)]), "slate")
    m.add(cube(0, half - cut, high, high + 0.25, back, front - 0.4, 0), "slate")
    if low > 0:
        m.add(cube(0, half, low - 0.1, low, back, front - 0.4, 0), "slate")


def gate(_only=()):
    """Where the machines come from: two leaves of steel as tall as a ship's leg, in a frame that is thicker than a robot."""
    m = Piece()
    m.part("frame", twin=True, share=0.95)
    _mouth(m, 3.5, 0.0, 4.5, 1.0, 0.7)
    m.add(slant([(3.5, 0), (HALF, 0), (HALF, 1.0), (3.5, 1.0)], 2.0, DEEP), "wall")
    m.fine(lambda: bolts(grid((3.75, 4.35), (2.0, 2.8, 4.2, 5.1), DEEP), (0, 0, 1), 0.06), "gun")
    m.fine(lambda: [cube(3.5, HALF, y, y + 0.05, DEEP - 0.01, DEEP + 0.02, 0) for y in (1.5, 3.5)], "slate")
    # The guard of its foot, that is hit by all that comes in.
    m.part("guard", twin=True, share=1.1)
    m.add(side([(0.9, 0), (2.95, 0), (2.95, 0.9), (2.6, 1.3), (0.9, 1.3)], 3.42, 4.5), "honey")
    m.fine(lambda: _stripes(3.44, 4.48, 0.08, 0.86, 2.95, 0.2, 0.25), "ink")
    # Over it, a box with the motor of the leaves and its lamp.
    m.add(slant([(0, 4.62), (2.3, 4.62), (2.6, 4.9), (2.6, 5.36), (0, 5.36)], DEEP - 0.1, DEEP + 0.32), "slate")
    m.glow(cube(0, 1.9, 4.86, 5.08, DEEP + 0.3, DEEP + 0.35, 0), AMBER)
    m.glow([cube(3.3, 3.42, 1.35, 3.42, DEEP - 0.02, DEEP + 0.03, 0),
            slant([(3.3, 3.42), (3.42, 3.42), (2.45, 4.41), (2.45, 4.29)], DEEP - 0.02, DEEP + 0.03)], CYAN)
    m.part("leaf", twin=True, share=1.05)
    leaf = [(0.05, 0), (3.5, 0), (3.5, 3.5), (2.5, 4.5), (0.05, 4.5)]
    m.add(slant(leaf, 0.6, 0.95), "azure")
    m.add(slant([(0.55, 0.95), (3.1, 0.95), (3.1, 1.9), (0.55, 1.9)], 0.9, 1.08), "navy")
    m.add(slant([(0.55, 2.25), (3.1, 2.25), (3.1, 3.3), (2.35, 4.05), (0.55, 4.05)], 0.9, 1.08), "navy")
    m.add(cube(0.05, 0.4, 0, 4.5, 0.9, 1.16, 0.03), "gun")
    m.add(cube(0.05, 3.5, 0, 0.62, 0.9, 1.2, 0.03), "honey")
    m.fine(lambda: _stripes(0.1, 3.45, 0.06, 0.56, 1.2, 0.3, 0.25), "ink")
    m.fine(lambda: [cube(0.75, 2.9, y, y + 0.09, 1.05, 1.13, 0.02) for y in (1.2, 1.42, 1.64, 2.55, 2.85, 3.15)], "slate")
    m.fine(lambda: bolts(grid((0.22,), (0.9, 1.7, 2.5, 3.3, 4.1), 1.16), (0, 0, 1), 0.06), "steel")
    return m


def shop(_only=()):
    """The workshop of the engines: one of them opened on its stand, under a hoist, and a bench with its lamp."""
    m = Piece()
    m.part("frame", twin=True, share=0.9)
    _mouth(m, 3.9, 0.5, 4.7, 0.6, -0.2)
    m.add(cube(0, HALF, 0.0, 0.2, 2.4, DEEP + 0.1, 0.03), "slate")
    m.add(cube(0, 3.9, 0.5, 4.7, -0.3, -0.2, 0), "navy")
    m.fine(lambda: bolts(grid((4.1, 4.45), (0.8, 2.0, 3.2, 4.4), DEEP), (0, 0, 1), 0.055), "gun")
    m.fine(lambda: [cube(x - 0.02, x + 0.02, 0.5, 4.7, -0.21, -0.14, 0) for x in (0.7, 1.9, 3.1)], "slate")
    m.glow(cube(0, 3.1, 4.62, 4.72, 0.9, 1.35, 0), WARM)
    m.glow(cube(0.0, 3.2, 4.83, 4.91, DEEP - 0.02, DEEP + 0.03, 0), CYAN)
    # The engine lies along the wall, without its covers.
    m.part("engine", share=1.25)
    at = (0, 2.15, 1.0)
    turned = lambda p: sh.lathe(p, axis="x", around=36, at=at)
    m.add(turned([(0, -2.9), (0.3, -2.9), (0.92, -2.55), (0.98, -2.2), (0.98, -1.2), (0, -1.2)]), "white")
    m.add(turned([(0, -1.2), (0.62, -1.2), (0.62, 0.7), (0, 0.7)]), "gun")
    m.add([turned([(0.5, x), (0.86, x), (0.86, x + 0.2), (0.5, x + 0.2)]) for x in (-0.95, -0.42, 0.11)], "copper")
    m.add(turned([(0, 0.55), (0.98, 0.55), (0.98, 1.25), (0.8, 1.5), (0, 1.5)]), "honey")
    m.add(turned([(0, 1.5), (0.5, 1.5), (0.62, 1.9), (0.92, 2.75), (0.8, 2.75), (0.5, 1.95), (0, 1.9)]), "slate")
    m.fine(lambda: [turned([(0.95, x), (1.0, x), (1.0, x + 0.08), (0.95, x + 0.08)]) for x in (-2.1, -1.4, 0.7, 1.1)], "slate")
    m.add([sh.tube(sh.curve([(-1.25, 2.95, 1.35), (-0.5, 3.12, 1.45), (0.2, 3.1, 1.45), (0.75, 2.98, 1.35)], 10), 0.07, 10),
           sh.tube(sh.curve([(-1.25, 2.3, 1.95), (-0.5, 2.25, 1.93), (0.2, 2.35, 1.93), (0.75, 2.3, 1.95)], 10), 0.06, 10)], "azure")
    m.part("stand", twin=True)
    m.add(slant([(0.9, 0.5), (1.9, 0.5), (1.75, 1.4), (1.05, 1.4)], 0.45, 1.65), "honey")
    m.add(cube(0, 1.0, 0.5, 0.72, 0.6, 1.5, 0.02), "slate")
    # Beside it, what is needed to mend it.
    m.part("rack", twin=True, share=0.9)
    m.add(cube(2.95, 3.85, 0.5, 3.6, 0.0, 0.9, 0.04), "slate")
    m.fine(lambda: [cube(3.05, 3.75, y, y + 0.44, 0.88, 0.94, 0.03) for y in np.arange(0.62, 3.1, 0.5)], "honey")
    m.fine(lambda: [cube(3.25, 3.55, y, y + 0.05, 0.93, 0.98, 0.01) for y in np.arange(0.9, 3.4, 0.5)], "steel")
    m.glow(cube(3.1, 3.7, 3.25, 3.45, 0.88, 0.92, 0), CYAN)
    return m


def stores(_only=()):
    """The propellant: two great bottles lying one on the other behind a guard, with their valves."""
    m = Piece()
    m.part("frame", twin=True, share=0.9)
    _mouth(m, 3.9, 0.5, 4.7, 0.6, -0.2)
    m.add(cube(0, HALF, 0.0, 0.2, 2.4, DEEP + 0.1, 0.03), "slate")
    m.add(cube(0, 3.9, 0.5, 4.7, -0.3, -0.2, 0), "navy")
    m.fine(lambda: bolts(grid((4.1, 4.45), (0.8, 2.0, 3.2, 4.4), DEEP), (0, 0, 1), 0.055), "gun")
    m.glow(cube(0, 3.1, 4.62, 4.72, 1.2, 1.6, 0), WARM)
    m.glow(cube(0.0, 3.2, 4.83, 4.91, DEEP - 0.02, DEEP + 0.03, 0), CYAN)
    m.part("bottle", twin=True, copies=[again(move=(0, 1.92, -0.1))], share=1.15)
    at = (0, 1.52, 0.95)
    body = lambda p: _right(sh.lathe(p, axis="x", around=32, at=at))
    m.add(body([(0, -3.35), (0.5, -3.3), (0.86, -3.0), (0.92, -2.7), (0.92, 2.7), (0.86, 3.0), (0.5, 3.3), (0, 3.35)]), "white")
    m.add(body([(0.85, 0.5), (0.95, 0.5), (0.95, 1.15), (0.85, 1.15)]), "honey")
    m.fine(lambda: [body([(0.85, x), (0.945, x), (0.945, x + 0.1), (0.85, x + 0.1)]) for x in (0.0, 1.9, 2.5)], "slate")
    m.part("cradle", twin=True)
    m.add(slant([(1.5, 0.5), (1.9, 0.5), (1.9, 4.0), (1.5, 4.0)], 0.0, 0.3), "slate")
    m.add(slant([(1.5, 0.5), (1.9, 0.5), (1.9, 0.95), (1.5, 0.95)], 0.0, 1.9), "slate")
    m.add([sh.tube([(0, 2.48, 1.72), (3.85, 2.48, 1.72)], 0.1, 12)], "copper")
    m.add([sh.tube([(x, 0.55, 1.95), (x, 2.48, 1.72)], 0.07, 10) for x in (0.8, 3.2)], "copper")
    m.add(sh.lathe([(0.2, -0.04), (0.28, -0.04), (0.28, 0.04), (0.2, 0.04)], axis="z", around=20, at=(3.2, 2.48, 1.9)), "honey")
    m.add(cube(0, 3.9, 0.78, 0.9, 2.05, 2.15, 0.02), "honey")
    m.add(cube(0, 3.9, 1.22, 1.34, 2.05, 2.15, 0.02), "honey")
    return m


def _right(solid):
    """Of something turned around x, what there is at x > 0, open."""
    points = solid._points()
    faces = [tuple(f.vertices) for f in solid.thing.data.polygons if points[list(f.vertices)][:, 0].max() > 1e-4]
    return sh.from_faces(np.maximum(points, [0, -99, -99]), faces)


def power(_only=()):
    """The batteries of the ships: six cells that fill up, with their light in the middle."""
    m = Piece()
    m.part("frame", twin=True, share=0.9)
    _mouth(m, 3.9, 0.5, 4.7, 0.6, -0.2)
    m.add(cube(0, HALF, 0.0, 0.2, 2.4, DEEP + 0.1, 0.03), "slate")
    m.add(cube(0, 3.9, 0.5, 4.7, -0.3, -0.2, 0), "navy")
    m.fine(lambda: bolts(grid((4.1, 4.45), (0.8, 2.0, 3.2, 4.4), DEEP), (0, 0, 1), 0.055), "gun")
    m.glow(cube(0, 3.1, 4.62, 4.72, 1.4, 1.8, 0), WARM)
    m.glow(cube(0.0, 3.2, 4.83, 4.91, DEEP - 0.02, DEEP + 0.03, 0), CYAN)
    m.part("cell", twin=True, copies=[again(move=(1.24, 0, 0)), again(move=(2.48, 0, 0))], share=1.15)
    m.add(slant([(0.08, 0.5), (1.18, 0.5), (1.18, 3.6), (0.98, 3.9), (0.28, 3.9), (0.08, 3.6)], -0.1, 1.3), "white")
    m.add(slant([(0.08, 0.5), (1.18, 0.5), (1.18, 1.1), (0.08, 1.1)], -0.1, 1.42), "slate")
    m.add(slant([(0.26, 3.0), (1.0, 3.0), (1.0, 3.5), (0.26, 3.5)], 1.25, 1.4), "honey")
    m.fine(lambda: [cube(0.2, 1.06, y, y + 0.04, 1.28, 1.34, 0) for y in (1.3, 2.86)], "slate")
    m.fine(lambda: bolts(grid((0.2, 1.06), (0.62, 0.98), 1.42), (0, 0, 1), 0.05), "steel")
    m.add([sh.tube(sh.curve([(0.63, 3.85, 0.6), (0.63, 4.2, 0.6), (0.63, 4.45, 0.35), (0.63, 4.5, -0.2)], 7), 0.13, 12)], "copper")
    m.glow([cube(0.48, 0.78, y, y + 0.22, 1.28, 1.33, 0) for y in (1.45, 1.75, 2.05, 2.35)], 4)
    return m


def gallery(_only=()):
    """Over all that: who works there goes by it."""
    m = Piece()
    m.part("walk", twin=True, share=0.9)
    m.add(side([(0, GALLERY - 0.35), (DEEP - 0.1, GALLERY - 0.35), (DEEP + 0.35, GALLERY - 0.05), (DEEP + 0.35, TOP), (0, TOP)], 0, BAY), "slate")
    m.add(side([(DEEP + 0.25, GALLERY - 0.16), (DEEP + 0.46, GALLERY - 0.1), (DEEP + 0.46, TOP + 0.12), (DEEP + 0.25, TOP + 0.12)], 0, HALF), "honey")
    m.fine(lambda: _stripes(0.0, 0.9, GALLERY - 0.08, TOP + 0.1, DEEP + 0.46, 0.16, 0.16), "ink")
    for x in (1.2, 3.5):
        m.add(side([(DEEP - 0.3, GALLERY - 0.35), (DEEP - 0.3, GALLERY - 1.1), (DEEP + 0.05, GALLERY - 1.0), (DEEP + 0.3, GALLERY - 0.1)], x - 0.14, x + 0.14), "slate")
    m.part("rail", twin=True, share=0.9)
    z = DEEP + 0.22
    for x in (0.9, 2.7, 4.5):
        m.add(cube(x - 0.05, x + 0.05, TOP, TOP + 1.02, z - 0.05, z + 0.05, 0), "gun")
    m.add(cube(0, HALF, TOP + 1.0, TOP + 1.12, z - 0.06, z + 0.06, 0.02), "honey")
    m.add(cube(0, HALF, TOP + 0.5, TOP + 0.56, z - 0.03, z + 0.03, 0), "steel")
    m.glow(cube(0, 3.6, GALLERY - 0.42, GALLERY - 0.33, 1.5, 1.8, 0), WHITE)
    return m


def _upper(m):
    """The wall over the gallery, around its panel."""
    m.part("wall", twin=True, share=0.8)
    m.add(panels((0, 2.0, 3.9), (TOP, 7.2), -0.1, 0.1), "wall")
    m.add(panels((3.9, BAY), (TOP, 8.4, BEND - 0.7), -0.1, 0.1), "wall")
    m.add(panels((0, 2.0, 3.9), (11.25, BEND - 0.7), -0.1, 0.1), "wall")
    # A rail of pipes under the bend.
    m.add(side([(0, BEND - 0.7), (0.55, BEND - 0.7), (0.75, BEND - 0.45), (0.75, BEND + 0.1), (0, BEND + 0.1)], 0, BAY), "slate")
    m.glow(cube(0, 4.2, BEND - 0.5, BEND - 0.42, 0.73, 0.78, 0), CYAN)
    m.fine(lambda: bolts(grid((4.05, 4.5), (6.1, 8.2, 8.6, 11.1), 0.1), (0, 0, 1), 0.06), "gun")


def plate(_only=()):
    """A panel for the number of a gate, or for a display, that are of the game."""
    m = Piece()
    _upper(m)
    m.part("panel", twin=True, share=0.9)
    m.add(slant([(0, 7.2), (3.3, 7.2), (3.9, 7.8), (3.9, 10.65), (3.3, 11.25), (0, 11.25)], -0.1, 0.16), "navy")
    edge = [(3.3, 7.2), (3.9, 7.8), (3.9, 10.65), (3.3, 11.25)]
    for (ax, ay), (bx, by) in zip([(0, 7.2), *edge], [*edge, (0, 11.25)]):
        way = np.array([bx - ax, by - ay]) / np.hypot(bx - ax, by - ay)
        out = np.array([way[1], -way[0]]) * 0.2
        m.add(slant([(ax, ay), (bx, by), (bx - out[0], by - out[1]), (ax - out[0], ay - out[1])], 0.0, 0.42), "slate")
    return m


def vents(_only=()):
    """The air: two mouths as tall as a robot, with their fans behind a grille. The fans are of the game."""
    m = Piece()
    _upper(m)
    m.part("box", twin=True, share=0.9)
    m.add(cube(0, 3.9, 7.2, 11.25, -0.9, -0.8, 0), "slate")
    frame = sh.prism([(0, 7.2), (3.9, 7.2), (3.9, 11.25), (0, 11.25)], -0.1, 0.2, "z") - sh.lathe([(0, -1), (1.6, -1), (1.6, 1), (0, 1)], axis="z", around=40, at=(1.95, 9.22, 0))
    m.add(frame, "slate")
    m.add(sh.lathe([(1.6, -0.8), (1.68, -0.8), (1.68, 0.1), (1.86, 0.34), (1.72, 0.42), (1.6, 0.2)], axis="z", around=40, at=(1.95, 9.22, 0)), "honey")
    m.fine(lambda: bolts([(1.95 + x, 9.22 + y, 0.2) for x, y in sh.around(4, 2.45, 45)], (0, 0, 1), 0.08), "steel")
    return m


def slope(_only=()):
    """What goes up from there to the roof, with its lamps. It leans 45 degrees."""
    m = Piece()
    c = np.sqrt(0.5)
    at = lambda u, d: (BEND + c * (u - d), c * (u + d))
    bar = lambda x0, x1, u0, u1, d0, d1: hull([(x, *at(u, d)) for d in (d0, d1) for x, u in ((x0, u0), (x1, u0), (x1, u1), (x0, u1))])
    long = 9.0 / c
    m.part("skin", twin=True, share=0.6)
    for k, (u0, u1, coat) in enumerate(((0.6, 2.35, "wall"), (4.85, 7.15, "wall"), (9.65, long + 0.2, "wall"))):
        m.add(bar(0, BAY, u0, u1, -0.2, 0.12), coat)
    for u0, u1 in ((2.35, 4.85), (7.15, 9.65)):
        m.add(bar(3.9, BAY, u0, u1, -0.2, 0.12), "navy")
        m.add(bar(0, 3.9, u0, u1, -0.5, -0.35), "navy")
        # The lips of the hole of its lamp.
        m.add(bar(0, 4.1, u0 - 0.16, u0, -0.45, 0.3), "slate")
        m.add(bar(0, 4.1, u1, u1 + 0.16, -0.45, 0.3), "slate")
        m.add(bar(3.9, 4.1, u0, u1, -0.45, 0.3), "slate")
        m.glow(bar(0, 3.5, (u0 + u1) / 2 - 0.34, (u0 + u1) / 2 + 0.34, -0.36, -0.3), WHITE)
        m.fine(lambda: [bar(x - 0.03, x + 0.03, u0, u1, -0.35, 0.2) for x in (1.2, 2.4, 3.6)], "gun")
    return m


def _arch(inward, outward):
    """Half of a section that follows the outline of the hall, between two distances from it."""
    k = np.tan(np.radians(22.5))
    line = lambda d: [(WALL - d, 0.0), (WALL - d, BEND - d * k), (FLAT - d * k, CEILING - d), (0.0, CEILING - d)]
    return line(inward) + line(outward)[::-1]


def rib(_only=()):
    """What carries the hall. It is as it is there: x across it, from its middle, and z along it."""
    m = Piece()
    m.part("web", twin=True, share=0.5)
    m.add(slant(_arch(-0.4, 1.3), -0.5, 0.5), "navy")
    # The holes that make it lighter.
    holes = [(WALL - 0.62, y, 0) for y in (3.3, 5.1, 6.9, 8.7)] + [(23.8 + t * 3.0, 17.2 + 0.83 - t * 3.0 - 0.45, 0) for t in (-0.85, 0.0, 0.85)]
    m.fine(lambda: [sh.lathe([(0.34, s * 0.5), (0.46, s * 0.5), (0.46, s * 0.58), (0.34, s * 0.58)], axis="z", around=24, at=at) for at in holes for s in (-1, 1)], "honey")
    m.part("flange", twin=True, share=0.62)
    m.add(slant(_arch(1.1, 1.5), -0.95, 0.95), "white")
    m.glow(slant(_arch(1.48, 1.53), -0.06, 0.06), CYAN)
    m.fine(lambda: [slant(_arch(1.45, 1.51), s * 0.3 - 0.03, s * 0.3 + 0.03) for s in (-1, 1)], "slate")
    m.part("foot", twin=True, share=0.9)
    m.add(slant([(WALL + 0.2, 0), (WALL - 2.15, 0), (WALL - 2.15, 1.15), (WALL - 1.75, 1.95), (WALL + 0.2, 1.95)], -1.35, 1.35), "slate")
    m.add(slant([(WALL - 1.0, 0.0), (WALL - 2.28, 0.0), (WALL - 2.28, 0.85), (WALL - 1.0, 0.85)], -1.45, 1.45), "honey")
    m.fine(lambda: [s.turn("y", -90, (WALL - 2.28, 0, 0)).move(0, 0, 0) for s in _stripes(WALL - 2.28 - 1.4, WALL - 2.28 + 1.4, 0.06, 0.8, 0.0, 0.3, 0.3)], "ink")
    # Its joint: with the cold and the heat the hall grows and shrinks.
    m.part("joint", twin=True, share=0.9)
    bend = (WALL - 1.0, BEND - 0.35)
    m.add(sh.drum(0.95, -1.12, 1.12, axis="z", around=28, at=(*bend, 0)), "slate")
    m.add(sh.drum(0.55, -1.24, 1.24, axis="z", around=24, at=(*bend, 0)), "honey")
    m.fine(lambda: bolts([(bend[0] + x, bend[1] + y, s * 1.12) for s in (-1, 1) for x, y in sh.around(8, 0.75)], (0, 0, 1), 0.07), "steel")
    for s in (-1, 1):
        m.add(sh.tube([(WALL - 1.62, 7.6, s * 0.72), (WALL - 1.62, 9.3, s * 0.72)], 0.17, 12), "slate")
        m.add(sh.tube([(WALL - 1.62, 9.3, s * 0.72), (bend[0] - 0.45, bend[1] - 0.3, s * 0.72)], 0.1, 10), "steel")
    return m


def roof(_only=()):
    """What is over the hall between two ribs: trays with their lamps. x across it, from its middle, and z along it."""
    m = Piece()
    m.part("deck", twin=True, share=0.45)
    m.add(cube(0, FLAT + 0.3, CEILING, CEILING + 0.2, -BAY, BAY, 0), "navy")
    m.part("middle", twin=True, share=0.6)
    tray = lambda x0, x1, z: hull([(x0, CEILING + 0.05, -z), (x1, CEILING + 0.05, -z), (x1, CEILING + 0.05, z), (x0, CEILING + 0.05, z),
                                   (x0 + (0.45 if x0 else 0.0), CEILING - 0.6, -z + 0.45), (x1 - 0.45, CEILING - 0.6, -z + 0.45), (x1 - 0.45, CEILING - 0.6, z - 0.45), (x0 + (0.45 if x0 else 0.0), CEILING - 0.6, z - 0.45)])
    m.add(tray(0, 4.9, 4.0), "wall")
    m.add(tray(9.3, 18.6, 4.0), "wall")
    m.fine(lambda: [cube(a, b, CEILING - 0.66, CEILING - 0.58, -3.55, 3.55, 0.03) for a, b in ((0.0, 0.05), (2.3, 2.36), (11.6, 11.66), (16.2, 16.26))], "slate")
    m.glow(cube(0.9, 1.7, CEILING - 0.66, CEILING - 0.58, -3.2, 3.2, 0), WHITE)
    m.glow(cube(13.5, 14.3, CEILING - 0.66, CEILING - 0.58, -3.2, 3.2, 0), WHITE)
    return m


def trunk(_only=()):
    """The two beams that go along the roof, with the pipes that hang from them: a stretch between two ribs."""
    m = Piece()
    m.part("beam", twin=True, share=0.6)
    m.add(cube(6.0, 8.1, CEILING - 1.55, CEILING - 0.1, -BAY, BAY, 0.06), "white")
    m.add(cube(5.85, 8.25, CEILING - 1.75, CEILING - 1.5, -BAY, BAY, 0.04), "slate")
    m.fine(lambda: [cube(x0, x1, CEILING - 1.2, CEILING - 0.5, z - 0.6, z + 0.6, 0.02) for x0, x1 in ((5.96, 6.02), (8.08, 8.14)) for z in (-4.0, -2.0, 0.0, 2.0, 4.0)], "navy")
    m.fine(lambda: [cube(x0, x1, CEILING - 0.45, CEILING - 0.4, -BAY, BAY, 0) for x0, x1 in ((5.95, 6.02), (8.08, 8.15))], "honey")
    m.part("pipes", twin=True, share=0.6)
    for x, y, r, coat in ((8.85, CEILING - 0.75, 0.4, "honey"), (5.3, CEILING - 0.6, 0.26, "copper")):
        way = [(x, y, -BAY), (x, y, BAY)]
        m.add(sh.tube(way, r, 20), coat)
        m.fine(lambda: bands(way, r, 2.75, 0.2, 0.05), "slate")
    return m
