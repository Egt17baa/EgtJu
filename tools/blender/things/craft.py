"""What flies around the station: the ship that comes, and the capsule that leaves. They look at +Z here, with their middle at the origin."""
import numpy as np

from .. import shapes as sh
from ..model import again
from ..room_model import Piece, bolts, cube, pane, side

PIECES = ("ship", "capsule")


def _squashed(solid, x, y):
    return solid.warp(lambda p: p * np.array([x, y, 1.0]))


def ship(_only=()):
    """A rescue ship, 17.20 long and 6.60 wide with its engines: a round hull, the glass of its bridge, its hold and two nacelles."""
    m = Piece()
    hull = [(0, -7.2), (1.25, -7.2), (1.55, -6.6), (1.75, -4.0), (1.80, 1.5), (1.66, 4.4), (1.28, 6.6), (0.72, 8.0), (0.26, 8.55), (0, 8.6)]
    radius = lambda z: np.interp(z, [p[1] for p in hull[1:-1]], [p[0] for p in hull[1:-1]])
    m.part("hull", share=1.1)
    m.add(_squashed(sh.lathe(hull, "z", 28), 1.06, 1.0), "white")
    if sh.is_fine():
        belt = lambda z0, z1, d, coat: m.add(_squashed(sh.lathe([(radius(z0) - 0.1, z0), (radius(z0) + d, z0), (radius((z0 + z1) / 2) + d, (z0 + z1) / 2), (radius(z1) + d, z1), (radius(z1) - 0.1, z1)], "z", 72), 1.06, 1.0), coat)
        belt(3.2, 3.9, 0.02, "amber")
        belt(4.02, 4.14, 0.02, "amber")
        belt(-6.5, -5.5, 0.03, "teal")
        for z in (-4.4, -2.2, 0.0, 2.2):
            belt(z, z + 0.05, 0.035, "pearl")
        for s in (-1, 1):
            m.add([cube(min(s * 1.70, s * 1.97), max(s * 1.70, s * 1.97), -0.62 + k * 0.001, -0.42, z, z + 1.9, 0.03) for k, z in enumerate((-4.2, -2.0, 0.2))], "teal")
            m.add([cube(min(s * 1.70, s * 2.0), max(s * 1.70, s * 2.0), 0.02, 0.62, z, z + 0.86, 0.06) for z in (-1.75, -0.6, 0.55, 1.7)], "slate")
        m.add(bolts([(0.5 * s, 1.72, z) for s in (-1, 1) for z in np.arange(-4, 2.1, 0.75)], (0, 1, 0), 0.045), "steel")
    for s in (-1, 1):
        for z in (-1.67, -0.52, 0.63, 1.78):
            m.glow(pane(*((-z - 0.70, -z) if s > 0 else (z, z + 0.70)), 0.12, 0.52, 2.02).turn("y", 90 * s), 2)
    m.part("bridge", twin=True)
    m.add(side([(4.05, 1.1), (4.05, 2.05), (1.2, 2.10), (0.2, 1.6), (0.2, 1.1)], 0, 1.02), "white")
    m.add(side([(4.0, 1.0), (5.75, 1.0), (4.70, 2.02), (4.0, 2.02)], 0, 1.0), "glass")
    m.fine(lambda: [side([(4.0, 1.0), (5.80, 1.0), (4.73, 2.05), (4.0, 2.05)], x - 0.035, x + 0.035) for x in (0.0, 0.50, 0.985)], "white")
    m.fine(lambda: cube(0, 1.05, 2.05, 2.16, 1.2, 4.3, 0.03), "teal")
    m.part("hold")
    m.add(side([(-5.4, -1.1), (2.6, -1.1), (2.0, -2.05), (-4.9, -2.05)], -1.25, 1.25), "slate")
    m.fine(lambda: [cube(-1.3, 1.3, -1.95, -1.2, z, z + 0.16, 0.03) for z in (-4.4, -2.6, -0.8, 1.0)], "navy")
    m.part("nacelle", twin=True, share=1.1)
    m.add(sh.lathe([(0, -8.3), (0.42, -8.2), (0.62, -7.9), (0.78, -7.0), (0.86, -4.8), (0.78, -3.0), (0.50, -2.1), (0, -1.9)], "z", 20, (2.55, 0.35, 0)), "white")
    m.fine(lambda: sh.lathe([(0.7, -7.6), (0.80, -7.6), (0.84, -6.9), (0.7, -6.9)], "z", 48, (2.55, 0.35, 0)), "amber")
    m.fine(lambda: sh.lathe([(0.5, -3.3), (0.84, -3.3), (0.72, -2.7), (0.5, -2.7)], "z", 48, (2.55, 0.35, 0)), "teal")
    m.add(side([(-6.6, 0.15), (-3.4, 0.15), (-4.0, 0.55), (-6.2, 0.55)], 1.4, 2.2), "pearl")
    m.glow(sh.drum(0.36, -8.34, -8.28, "z", 14, (2.55, 0.35, 0)), 0)
    m.part("tail")
    m.add(side([(-7.0, 1.3), (-4.6, 1.5), (-6.2, 3.3), (-7.3, 3.3)], -0.11, 0.11), "teal")
    m.fine(lambda: side([(-7.02, 2.7), (-5.7, 2.7), (-6.2, 3.32), (-7.32, 3.32)], -0.125, 0.125), "amber")
    m.add(sh.lathe([(0, -7.9), (0.95, -7.9), (1.15, -7.1), (0, -7.1)], "z", 20), "gun")
    m.glow(sh.drum(0.72, -7.96, -7.9, "z", 16), 0)
    m.part("ring")
    m.add(sh.lathe([(0.34, 8.3), (0.56, 8.3), (0.56, 8.72), (0.34, 8.72)], "z", 16), "navy")
    for s in (-1, 1):
        m.glow(cube(s * 0.95 - 0.13, s * 0.95 + 0.13, -0.10, 0.10, 6.9, 7.45, 0), 1)
    return m


def capsule(_only=()):
    """One goes in it, standing: 5.20 long and 2.90 wide. Its jets are behind."""
    m = Piece()
    m.part("body", share=1.2)
    m.add(sh.lathe([(0, -2.1), (1.05, -2.1), (1.40, -1.5), (1.45, -0.6), (1.28, 0.9), (0.90, 1.9), (0.55, 2.35), (0, 2.4)], "z", 28), "white")
    if sh.is_fine():
        m.add(sh.lathe([(1.2, -1.45), (1.43, -1.5), (1.475, -0.95), (1.2, -0.95)], "z", 72), "amber")
        m.add([sh.lathe([(r - 0.1, z), (r + 0.03, z), (r + 0.03, z + 0.05), (r - 0.1, z + 0.05)], "z", 72) for z, r in ((-0.3, 1.41), (0.6, 1.31))], "slate")
        m.add([cube(-0.34, 0.34, -1.0, -0.84, 1.28, 1.47, 0.03).turn("z", a) for a in range(0, 360, 45)], "pearl")
    m.part("window")
    m.add(sh.lathe([(0.40, 0), (0.62, 0), (0.62, 0.13), (0.50, 0.17), (0.40, 0.10)], "z", 24).turn("x", -80).move(0, 1.30, 0.50), "navy")
    m.glow(sh.drum(0.42, 0.06, 0.09, "z", 20).turn("x", -80).move(0, 1.30, 0.50), 2)
    m.part("jet", copies=tuple(again(turn=("z", 90.0 * k)) for k in range(1, 4)))
    m.add(sh.lathe([(0, -2.6), (0.34, -2.6), (0.20, -2.05), (0, -2.0)], "z", 14, (0.55, 0.55, 0)), "gun")
    m.glow(sh.drum(0.24, -2.64, -2.60, "z", 12, (0.55, 0.55, 0)), 0)
    m.part("leg", copies=tuple(again(turn=("z", 90.0 * k)) for k in range(1, 4)))
    m.add(side([(-1.7, 1.3), (0.4, 1.38), (0.1, 1.68), (-1.6, 1.68)], -0.16, 0.16).turn("z", 45), "navy")
    return m
