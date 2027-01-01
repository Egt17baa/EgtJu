"""The machine of the reactor around its core: two great magnets, one over the other, that hold it in the air; the clamps that
close on it, each one with its claw, its boom and what holds it; a ring that turns around it, and, in the pit, the pumps of the
coolant. And the two stations that feed it, at the sides of the room. The magnets, the claws, the booms and the ring have the
middle of the core at the origin; the turret and the hanger, their joint; the rest, the floor at y = 0."""
import numpy as np

from .. import shapes as sh
from ..model import again
from ..room_model import (Piece, bands, beam, bolts, cube, grid, half_of, hose, hull, panels, side, slant, slice_of)

#: The pieces of this set, in the order in which they are made.
PIECES = ("magnet", "base", "claw", "boom", "turret", "hanger", "ring", "cylinder", "piston", "brink", "pit", "station", "pedestal", "tender", "tender_head")
#: From where some of them are seen, in metres: what is not seen from there is left out.
SEEN = {"station": ((-16, 2, 22), (-5, 2, 24), (0, 2, 18), (5, 2, 24), (16, 2, 22), (-15, 4, 12), (15, 4, 12), (0, 9, 26),
                    *((side * x, y, z) for side in (-1, 1) for x, y, z in ((8, 3, 3), (8, 3, 8), (8, 3, 13), (6.5, 5, 10), (10, 6, 14),
                                                                           (25, 3, 34), (15, 3, 48), (22, 6, 18), (12, 8, 40), (4, 3, 55)))),
        "brink": ((0, 2, 22), (-6, 2, 20), (6, 2, 20), (0, 5, 8), (-8, 3, 12), (8, 3, 12)),
        "pit": ((0, 3, 18), (-6, 4, 18), (6, 4, 18), (-8, 4, 2), (8, 4, 2)),
        "base": tuple((20 * x, y, 20 * z) for y in (-10, -4) for x, z in ((0, 1), (0.87, 0.5), (0.87, -0.5), (0, -1), (-0.87, -0.5), (-0.87, 0.5)))}
CYAN, WHITE, WARM, AMBER = 0, 1, 2, 3
SIX = tuple(again(turn=("y", 60.0 * k)) for k in range(1, 6))
THREE = tuple(again(turn=("y", 120.0 * k)) for k in range(1, 3))


def _turned(profile, around=48, degrees=60.0):
    return slice_of(sh.lathe(profile, around=around), degrees)


def _around(solid, degrees):
    return solid.turn("y", degrees)


def magnet(_only=()):
    """The one under the core: it ends 4.9 metres from its middle, and begins at 10.6. The other one is the same, upside down."""
    m = Piece()
    m.part("body", copies=SIX)
    m.add(_turned([(0, -4.95), (1.5, -4.95), (1.75, -4.75), (2.55, -4.75), (3.15, -5.35), (3.15, -5.7), (2.5, -5.7), (0, -5.7)]), "graphite")
    m.glow(_turned([(1.52, -4.96), (1.52, -4.86), (1.78, -4.68), (1.78, -4.80)]), CYAN)
    m.add(_turned([(0, -5.7), (2.72, -5.7), (2.72, -8.5), (0, -8.5)]), "navy")
    m.add(_turned([(0, -8.4), (3.1, -8.4), (3.95, -8.75), (3.95, -9.55), (3.5, -9.8), (3.5, -10.6), (0, -10.6)]), "pearl")
    m.fine(lambda: [_around(sh.box(0.05, 0.5, 0.5, at=(0, -10.2, 3.5)), a) for a in (15, 45)], "slate")
    m.fine(lambda: [_around(sh.bolt((0, -9.15, 3.95), (0, 0, 1), 0.11), a) for a in (7.5, 22.5, 37.5, 52.5)], "steel")
    m.part("coil", copies=SIX, share=0.8)
    turns = 5
    step = 2.6 / turns
    for k in range(turns):
        y = -5.82 - step * (k + 0.5)
        r = 0.27
        m.add(_turned([(2.9 + r * np.cos(t), y + r * np.sin(t)) for t in np.arange(8) / 8 * 2 * np.pi]), "copper")
    # The clamps that hold the turns together.
    m.part("clamp", copies=SIX)
    m.add(_around(cube(-0.28, 0.28, -8.5, -5.5, 2.6, 3.42, 0.05), 30), "pearl")
    m.add(_around(cube(-0.14, 0.14, -8.2, -7.6, 3.42, 3.5, 0.02), 30), "azure")
    return m


def base(_only=()):
    """What holds the lower magnet, from the floor of the pit to its flange, from -16 to -10.6 from the middle of the core."""
    m = Piece()
    m.part("drum", copies=SIX, share=0.7)
    m.add(_turned([(0, -16.1), (5.4, -16.1), (5.4, -14.9), (4.6, -14.3), (4.6, -13.2), (4.2, -12.9), (3.4, -12.9), (3.4, -10.6), (0, -10.6)]), "plate")
    m.fine(lambda: [_around(cube(-0.55, 0.55, -12.5, -11.0, 3.2, 3.46, 0.04), 30)], "azure")
    m.fine(lambda: [_around(sh.bolt((0, -15.5, 5.4), (0, 0, 1), 0.12), a) for a in (5, 20, 40, 55)], "steel")
    m.glow(_around(cube(-1.1, 1.1, -13.8, -13.68, 4.5, 4.64, 0), 30), CYAN)
    m.part("leg", copies=SIX, share=0.7)
    m.add(side([(3.3, -16.1), (8.6, -16.1), (8.6, -15.3), (6.2, -14.6), (4.7, -11.6), (3.3, -11.2)], -0.45, 0.45), "pearl")
    m.add(side([(3.3, -13.6), (5.4, -14.5), (5.0, -12.9), (3.3, -12.4)], -0.5, 0.5), "navy")
    m.add(_around(sh.tube([(0, -16.0, 7.2), (0, -14.1, 7.2)], 0.42, 20), 30), "copper")
    m.add(_around(hose([(0, -14.1, 7.2), (0, -12.7, 6.6), (0, -11.9, 5.2), (0, -11.6, 3.3)], 0.3, 16, 10), 30), "azure")
    return m


def claw(_only=()):
    """What moves of a clamp: a head with a coil, two fingers that close on the core and the rod that comes out of the boom. The
    core is at y = 0 and it is under it, from 4.1 to 12.2. It is large, and dark against the light: it has to be seen from
    afar. There is no finger at -z: a magnet is there."""
    m = Piece()
    turned = lambda *profile: _turned(profile, 48, 120.0)
    m.part("head", copies=THREE, share=0.9)
    m.add(turned((0, -5.75), (0.9, -5.75), (1.3, -5.35), (1.45, -5.35), (1.45, -7.6), (0, -7.6)), "graphite")
    m.add(turned((1.4, -5.2), (1.85, -5.3), (1.97, -5.5), (1.97, -5.95), (1.8, -6.1), (1.4, -6.1)), "slate")
    m.glow(turned((1.22, -5.38), (1.22, -5.26), (1.42, -5.16), (1.42, -5.28)), CYAN)
    m.add([turned(*((1.55 + 0.19 * np.cos(t), y + 0.19 * np.sin(t)) for t in np.arange(8) / 8 * 2 * np.pi)) for y in (-6.36, -6.74, -7.12)], "copper")
    m.add(turned((0, -7.35), (1.75, -7.35), (1.92, -7.55), (1.92, -8.3), (1.5, -8.75), (0, -8.75)), "graphite")
    m.add(turned((1.85, -7.85), (1.99, -7.85), (1.99, -8.05), (1.85, -8.05)), "azure")
    m.part("rod", copies=THREE, share=0.6)
    m.add(turned((0, -8.7), (0.85, -8.7), (0.85, -12.2), (0, -12.2)), "steel")
    m.part("finger", twin=True)
    place = lambda solid: solid.turn("y", 60)
    m.add(place(side([(1.5, -8.2), (2.2, -8.2), (2.72, -6.9), (2.72, -5.2), (2.3, -4.45), (1.98, -4.6), (2.12, -5.3), (2.1, -6.6), (1.5, -7.4)], -0.44, 0.44)), "graphite")
    m.add(place(beam([(0, -8.0, 2.36), (0, -6.85, 2.82), (0, -5.3, 2.82)], 0.62, 0.16, cut=0.1)), "white")
    m.add(place(side([(2.0, -4.75), (2.44, -4.75), (2.08, -4.1), (1.9, -4.2)], -0.5, 0.5)), "copper")
    m.add(place(sh.tube([(-0.62, -7.95, 1.95), (0.62, -7.95, 1.95)], 0.42, 20)), "gun")
    m.add(place(sh.tube([(-0.70, -7.95, 1.95), (0.70, -7.95, 1.95)], 0.22, 16)), "copper")
    m.glow(place(cube(-0.07, 0.07, -7.0, -5.5, 2.86, 2.93, 0)), CYAN)
    return m


def boom(_only=()):
    """The arm of a clamp, that does not move: the rod of the claw goes in by its sleeve, and it ends in its joint, at 15.6."""
    m = Piece()
    m.part("sleeve", twin=True, share=0.9)
    turned = lambda *profile: half_of(sh.lathe(profile, around=40))
    m.add(turned((0.86, -9.3), (1.4, -9.3), (1.65, -9.55), (1.65, -10.4), (1.4, -10.7), (0.86, -10.7)), "pearl")
    m.add(turned((1.6, -9.85), (1.76, -9.85), (1.76, -10.15), (1.6, -10.15)), "copper")
    m.part("body", twin=True)
    m.add(side([(-1.0, -10.6), (1.0, -10.6), (1.38, -11.6), (1.38, -15.6), (-1.38, -15.6), (-1.38, -11.6)], 0, 1.0), "graphite")
    m.add(cube(0.98, 1.16, -13.23, -11.75, -0.9, 0.9), "white")
    m.add(cube(0.98, 1.16, -15.1, -13.27, -0.9, 0.9), "navy")
    m.add(cube(1.14, 1.24, -14.75, -13.6, -0.55, 0.55), "azure")
    m.add([cube(0, 0.72, -15.0, -11.8, *sorted((z, z * 1.1))) for z in (-1.37, 1.37)], "navy")
    m.glow(cube(1.15, 1.2, -12.95, -12.05, -0.08, 0.08, 0), CYAN)
    m.fine(lambda: bolts([(1.16, y, z) for y in (-14.95, -13.42, -13.08, -11.9) for z in (-0.85, 0.85)], (1, 0, 0), 0.07), "gun")
    # The pistons that push the sleeve, over it and under it.
    m.part("pistons", twin=True, share=0.8)
    for z in (-1.78, 1.78):
        m.add(sh.tube([(0.5, -15.0, z), (0.5, -12.5, z)], 0.27, 20), "azure")
        m.add(sh.tube([(0.5, -12.5, z), (0.5, -10.2, z)], 0.14, 14), "steel")
        m.add(cube(0.2, 0.8, -10.4, -9.95, *sorted((z * 0.86, z * 1.1))), "gun")
    return m


def turret(_only=()):
    """What holds a boom from the floor of the pit, that is some 5 metres under its joint."""
    m = Piece()
    m.part("joint", twin=True)
    m.add(sh.tube([(0, 0, 0), (1.35, 0, 0)], 1.9, 36), "graphite")
    m.add(sh.tube([(1.02, 0, 0), (1.22, 0, 0)], 2.02, 36), "copper")
    m.add(sh.tube([(1.95, 0, 0), (2.2, 0, 0)], 1.15, 32), "white")
    m.add(sh.tube([(2.2, 0, 0), (2.32, 0, 0)], 0.5, 24), "copper")
    m.fine(lambda: bolts([(2.2, 0.85 * np.cos(a), 0.85 * np.sin(a)) for a in np.arange(8) / 8 * 2 * np.pi], (1, 0, 0), 0.09), "gun")
    m.part("cheek", twin=True)
    m.add(side([(-2.2, -3.7), (2.2, -3.7), (1.75, -0.4), (1.2, 1.1), (0.5, 1.55), (-0.5, 1.55), (-1.2, 1.1), (-1.75, -0.4)], 1.4, 1.95), "graphite")
    m.add(side([(-1.7, -3.3), (1.7, -3.3), (1.45, -1.5), (-1.45, -1.5)], 1.93, 2.07), "navy")
    m.glow(cube(2.05, 2.1, -2.45, -2.3, -1.1, 1.1, 0), CYAN)
    m.part("base", twin=True, share=0.7)
    turned = lambda *profile: half_of(sh.lathe(profile, around=48))
    m.add(turned((0, -3.6), (2.45, -3.6), (2.7, -3.85), (2.7, -4.7), (3.0, -5.0), (3.0, -5.6), (0, -5.6)), "plate")
    m.add(turned((2.65, -4.2), (2.78, -4.2), (2.78, -4.45), (2.65, -4.45)), "azure")
    return m


def hanger(_only=()):
    """What holds a boom from the dome, around it: its joint is hidden over the plates."""
    m = Piece()
    m.part("flange", twin=True)
    turned = lambda *profile: half_of(sh.lathe(profile, around=48))
    m.add(turned((0, -0.75), (2.1, -0.75), (2.5, -0.35), (2.5, 1.3), (0, 1.3)), "graphite")
    m.add(turned((2.42, -0.1), (2.62, -0.1), (2.62, 0.2), (2.42, 0.2)), "copper")
    m.add(turned((1.9, -0.92), (2.1, -0.92), (2.1, -0.7), (1.9, -0.7)), "white")
    m.fine(lambda: [sh.bolt((2.28 * np.sin(a), -0.57, 2.28 * np.cos(a)), (np.sin(a) * 0.7, -0.7, np.cos(a) * 0.7), 0.1) for a in np.radians((15, 45, 75, 105, 135, 165))], "steel")
    return m


def ring(_only=()):
    """The one that turns around the core: eight magnets in a heavy hoop."""
    m = Piece()
    copies = tuple(again(turn=("y", 45.0 * k)) for k in range(1, 8))
    m.part("hoop", copies=copies, share=0.8)
    m.add(_turned([(5.58, -0.4), (6.06, -0.4), (6.24, -0.22), (6.24, 0.22), (6.06, 0.4), (5.58, 0.4)], 72, 45.0), "navy")
    m.add(_turned([(6.18, -0.09), (6.32, -0.09), (6.32, 0.09), (6.18, 0.09)], 72, 45.0), "copper")
    m.part("magnet", copies=copies)
    place = lambda solid: solid.turn("y", 22.5)
    m.add(place(cube(-0.9, 0.9, -0.62, 0.62, 5.42, 6.56, 0.08)), "pearl")
    m.add([place(cube(x - 0.13, x + 0.13, -0.7, 0.7, 5.34, 6.64, 0.05)) for x in (-0.5, 0.5)], "copper")
    m.glow(place(cube(-0.2, 0.2, -0.3, 0.3, 6.54, 6.6, 0)), CYAN)
    return m


def cylinder(_only=()):
    """One of the pumps of the pit: what goes up and down in it is the piston. Its foot is the floor of the pit, at -3.5."""
    m = Piece()
    m.part("housing", copies=(again(turn=("y", 90)), again(turn=("y", 180)), again(turn=("y", 270))))
    m.add(_turned([(1.05, -3.5), (1.35, -3.5), (1.35, -2.9), (1.1, -2.7), (1.1, 0.0), (1.28, 0.1), (1.28, 0.55), (1.05, 0.65), (0.72, 0.65), (0.72, 0.0), (1.05, 0.0)], 32, 90.0), "plate")
    m.fine(lambda: [sh.bolt((1.28 * np.sin(a), 0.33, 1.28 * np.cos(a)), (np.sin(a), 0, np.cos(a)), 0.07) for a in np.radians((11, 34, 56, 79))], "gun")
    m.add(_turned([(1.05, -1.7), (1.18, -1.7), (1.18, -1.2), (1.05, -1.2)], 32, 90.0), "azure")
    m.add(hose([(0, -2.3, 1.05), (0, -2.3, 1.7), (0, -3.0, 2.1), (0, -3.5, 2.1)], 0.2, 14, 8).turn("y", 45), "copper")
    m.glow(_turned([(1.27, 0.24), (1.31, 0.24), (1.31, 0.32), (1.27, 0.32)], 32, 90.0), CYAN)
    return m


def piston(_only=()):
    """At its lowest: it goes up 1.5 metres."""
    m = Piece()
    m.part("rod", copies=(again(turn=("y", 90)), again(turn=("y", 180)), again(turn=("y", 270))))
    m.add(_turned([(0, -1.2), (0.62, -1.2), (0.62, 0.9), (0.95, 1.0), (0.95, 1.35), (0.7, 1.5), (0.4, 1.5), (0.4, 1.62), (0, 1.62)], 32, 90.0), "steel")
    m.part("cap", copies=(again(turn=("y", 90)), again(turn=("y", 180)), again(turn=("y", 270))))
    m.add(_turned([(0.66, 0.98), (1.0, 0.98), (1.0, 1.37), (0.72, 1.54), (0.66, 1.54)], 32, 90.0), "white")
    m.add(_turned([(0.98, 1.1), (1.03, 1.1), (1.03, 1.24), (0.98, 1.24)], 32, 90.0), "copper")
    return m


def brink(_only=()):
    """Ten degrees of the border of the pit: its parapet, with the rail of the tender, and the wall under it. Its z is how far
    it is from the middle of the pit, and it goes from -5 to 5 degrees."""
    m = Piece()
    wide = np.tan(np.radians(5.0))
    sector = lambda r0, r1, y0, y1, x0=0.0, x1=1.0: hull([(x * wide * r, y, r) for y in (y0, y1) for x, r in ((x0, r0), (x0, r1), (x1, r1), (x1, r0))])
    m.part("parapet", twin=True, share=1.4)
    m.add(sector(17.35, 17.95, 0.0, 0.62), "plate")
    m.add(sector(17.25, 18.0, 0.62, 0.78), "navy")
    m.add(sector(17.5, 17.62, 0.78, 0.9), "steel")
    m.add(sector(17.95, 18.02, 0.16, 0.48, 0.12, 0.88), "azure")
    m.add(sector(17.9, 18.08, 0.0, 0.1), "slate")
    m.glow(sector(17.94, 17.99, 0.53, 0.585, 0.0, 1.0), CYAN)
    m.fine(lambda: bolts([(x, 0.32, 18.02) for x in (0.27, 1.3)], (0, 0, 1)), "steel")
    m.part("wall", twin=True, share=0.7)
    m.add(sector(17.35, 17.6, -3.5, 0.0), "pearl")
    m.add(sh.tube([(0, -1.0, 17.15), (wide * 17.15, -1.0, 17.1)], 0.22, 16), "azure")
    m.add(sh.tube([(0, -1.65, 17.2), (wide * 17.2, -1.65, 17.15)], 0.15, 12), "copper")
    m.add(cube(0.0, 0.14, -3.5, -0.2, 17.05, 17.4, 0.03), "navy")
    return m


def pit(_only=()):
    """Thirty degrees of its floor: plates, a grating over the coolant that comes back, and a pipe that goes to the base."""
    m = Piece()
    wide = np.tan(np.radians(15.0))
    sector = lambda r0, r1, y0, y1, x0=0.0, x1=1.0: hull([(x * wide * r, y, r) for y in (y0, y1) for x, r in ((x0, r0), (x0, r1), (x1, r1), (x1, r0))])
    m.part("floor", twin=True, share=0.5)
    for a, b in ((5.0, 9.0), (9.05, 11.6), (15.4, 17.5)):
        m.add(sector(a, b, -3.7, -3.5), "slate" if a != 9.05 else "pearl")
    m.add(sector(11.6, 15.4, -4.0, -3.9), "navy")
    m.fine(lambda: [sector(r, r + 0.07, -3.62, -3.5) for r in np.arange(11.7, 15.4, 0.3)], "gun")
    m.add([sector(11.6, 15.4, -3.7, -3.48, x, x + 0.035) for x in (0.0, 0.48, 0.965)], "gun")
    m.glow([sector(11.9, 12.05, -3.9, -3.86), sector(14.95, 15.1, -3.9, -3.86)], CYAN)
    m.part("pipe", twin=True, share=0.6)
    m.add(half_of(sh.tube([(0, -3.15, 8.4), (0, -3.15, 17.4)], 0.36, 16)), "copper")
    return m


def station(_only=()):
    """A pumping station, and the way in from the rest of the ship, that is closed: half of it. Its z comes out of the wall, that is
    34 metres away: it takes from 0 to 15, and 6.6 metres to each side; from 0 to 10, 9.6."""
    m = Piece()
    m.part("gate", twin=True)
    m.add(panels((2.9, 4.1), (0, 2.6, 5.2), 13.4, 15.0), "plate")
    m.add(panels((0, 1.45, 2.9), (4.25, 5.2), 13.4, 15.0), "white")
    m.add(slant([(2.2, 4.25), (2.9, 3.5), (2.9, 4.25)], 13.4, 15.0), "plate")
    m.add(cube(0, 4.3, 5.2, 5.6, 12.6, 15.1), "navy")
    m.add(panels((0.0, 2.9), (0, 1.45, 2.9, 4.25), 13.4, 13.6), "pearl")
    m.add(cube(0.0, 0.12, 0, 4.25, 13.55, 13.72), "slate")
    m.add(cube(0.5, 2.5, 1.7, 2.6, 13.6, 13.75), "azure")
    m.fine(lambda: bolts(grid((3.05, 3.95), (0.2, 2.4, 2.8, 4.1, 4.4, 5.05), 15.0), (0, 0, 1), 0.055), "gun")
    m.glow([cube(0, 1.6, 4.62, 4.78, 14.97, 15.03, 0), cube(3.42, 3.52, 1.0, 3.9, 14.97, 15.03, 0)], CYAN)
    m.glow(cube(0.9, 2.1, 3.1, 3.22, 13.58, 13.64, 0), WARM)
    m.add(side([(13.4, 0), (15.0, 0), (15.0, 0.05), (13.4, 0.05)], 0, 2.9), "slate")
    # The step where the pumps are.
    m.part("plinth", twin=True, share=0.6)
    m.add(panels((4.1, 5.35, 6.6), (0, 0.9), 10.0, 15.0), "slate")
    m.add(panels((4.1, 6.0, 7.8, 9.6), (0, 0.9), 0.0, 10.0), "slate")
    m.add(panels((0, 2.05, 4.1), (0, 5.2), 0.0, 13.4), "plate")
    m.glow([cube(4.25, 6.5, 0.66, 0.74, 14.98, 15.03, 0), cube(6.65, 9.5, 0.66, 0.74, 9.98, 10.03, 0)], CYAN)
    # The pump of the front, and the tall one behind it.
    for name, x, z, r, low, high in (("pump", 5.35, 13.7, 1.08, 0.9, 4.9), ("tall", 7.9, 8.0, 1.55, 0.9, 7.2)):
        # A tank with its flanges, that are screwed, and its coils: with steps that are sharp, or from up close it would be a cushion.
        m.part(name, twin=True, share=1.3)
        turned = lambda *profile: sh.lathe([(r * out, up) for out, up in profile], around=64, at=(x, 0, z))
        coils = np.linspace(low + 1.15, high - 1.45, 4)
        # With lines in the open, beside each coil and halfway: the light is of the corners, and one inside a coil sees none.
        rows = sorted({round(float(y), 3) for y in (*(coils - 0.17), *(coils + 0.17), *((coils[1:] + coils[:-1]) / 2.0))})
        m.add(turned((0, low), (0.86, low), *((0.86, y) for y in rows), (0.86, high - 0.42), (0.70, high - 0.12), (0, high - 0.12)), "white")
        m.add([turned((0.8, low), (1.0, low), (1.0, low + 0.3), (0.8, low + 0.3)), turned((0.8, high - 0.75), (0.98, high - 0.75), (0.98, high - 0.5), (0.8, high - 0.5)),
               turned((0, high - 0.14), (0.42, high - 0.14), (0.42, high), (0, high))], "slate")
        m.add([turned((0.8, y - 0.11), (0.96, y - 0.11), (0.96, y + 0.11), (0.8, y + 0.11)) for y in coils], "copper")
        m.add(turned((0.8, low + 0.42), (0.875, low + 0.42), (0.875, low + 0.7), (0.8, low + 0.7)), "azure")
        around = [(float(np.sin(t)), float(np.cos(t))) for t in np.arange(20) / 20.0 * 2.0 * np.pi]
        m.fine(lambda: [sh.bolt((x + r * 0.93 * a, low + 0.3, z + r * 0.93 * b), (0, 1, 0), 0.045) for a, b in around], "gun")
        m.fine(lambda: [sh.bolt((x + r * 0.98 * a, high - 0.625, z + r * 0.98 * b), (a, 0, b), 0.045) for a, b in around], "gun")
        m.add(cube(x - 0.34, x + 0.34, low + 0.85, high - 1.1, z + r * 0.6, z + r * 1.06, 0.05), "azure")
        m.glow(cube(x - 0.07, x + 0.07, low + 1.1, high - 1.35, z + r * 1.05, z + r * 1.09, 0), CYAN)
    m.part("pipes", twin=True, share=0.8)
    m.add(hose([(5.35, 4.8, 13.7), (5.35, 5.9, 13.4), (5.35, 6.3, 12.2), (5.5, 6.3, 8.0), (5.5, 6.3, 3.0)], 0.38, 20, 12), "azure")
    # From the tall one to the roof of the way in.
    m.add(hose([(7.9, 7.1, 8.0), (7.9, 8.0, 8.0), (7.3, 8.75, 8.0), (5.6, 8.9, 8.0), (3.9, 8.75, 8.0), (3.2, 8.0, 8.0), (3.2, 5.2, 8.0)], 0.46, 24, 14), "copper")
    m.add(sh.lathe([(0.3, 5.15), (0.78, 5.15), (0.78, 5.4), (0.3, 5.4)], around=48, at=(3.2, 0, 8.0)), "slate")
    m.fine(lambda: bands([(5.5, 6.3, 8.0), (5.5, 6.3, 3.0)], 0.38, 1.6, 0.2, 0.05), "gun")
    m.add(cube(4.1, 9.6, 5.0, 5.35, 2.4, 3.6), "navy")
    m.add([cube(x - 0.2, x + 0.2, 0.9, 5.0, 2.6, 3.4) for x in (4.6, 9.2)], "navy")
    return m


def pedestal(_only=()):
    """Where the glove goes, at the edge of the pit: 1.14 metres high."""
    m = Piece()
    m.part("foot", twin=True, share=1.6)
    m.add(side([(-0.35, 0), (0.35, 0), (0.35, 0.12), (0.22, 0.24), (0.22, 0.8), (0.33, 0.95), (0.33, 1.06), (-0.33, 1.06), (-0.33, 0.95), (-0.22, 0.8), (-0.22, 0.24), (-0.35, 0.12)], 0, 0.3), "white")
    m.add(cube(0.28, 0.4, 0, 1.0, -0.2, 0.2), "graphite")
    m.add(half_of(sh.lathe([(0.14, 1.06), (0.3, 1.06), (0.3, 1.14), (0.2, 1.14), (0.14, 1.1)], around=32)), "copper")
    m.add(half_of(sh.lathe([(0, 1.0), (0.15, 1.0), (0.15, 1.08), (0, 1.08)], around=32)), "glass")
    m.glow([cube(0, 0.18, 0.36, 0.42, 0.21, 0.235, 0), cube(0, 0.18, 0.60, 0.66, 0.21, 0.235, 0)], CYAN)
    return m


def tender(_only=()):
    """What looks after the pumps: it goes along the rail of the parapet, that is at y = 0, and works towards its z. Its head is apart."""
    m = Piece()
    m.part("sled", twin=True, share=1.6)
    m.add(cube(0, 0.52, 0.04, 0.26, -0.24, 0.24, 0.05), "slate")
    m.add(cube(0.5, 0.6, 0.08, 0.22, -0.18, 0.18, 0.03), "azure")
    m.add(sh.tube([(0.34, 0.03, -0.3), (0.34, 0.03, 0.3)], 0.1, 16), "gun")
    m.part("body", twin=True, share=1.8)
    m.add(half_of(sh.lathe([(0, 0.24), (0.14, 0.24), (0.1, 0.45), (0.24, 0.55), (0.3, 0.7), (0.3, 0.95), (0.2, 1.08), (0.08, 1.1), (0.08, 1.2), (0, 1.2)], around=32)), "white")
    m.add(half_of(sh.lathe([(0.28, 0.72), (0.315, 0.72), (0.315, 0.8), (0.28, 0.8)], around=32)), "azure")
    m.glow(cube(0, 0.08, 0.86, 0.92, 0.27, 0.31, 0), CYAN)
    m.add(hose([(0.3, 0.9, 0.0), (0.46, 0.86, 0.05), (0.48, 0.66, 0.22), (0.34, 0.56, 0.5)], 0.055, 12, 8), "gun")
    m.add(sh.ball(0.1, (0.31, 0.92, 0.0), around=20), "copper")
    m.add(cube(0.27, 0.4, 0.49, 0.62, 0.46, 0.62, 0.02), "copper")
    return m


def tender_head(_only=()):
    """It turns around the origin, that is its neck, and looks at its z."""
    m = Piece()
    m.part("head", twin=True, share=2.0)
    m.add(half_of(sh.lathe([(0, 0.0), (0.16, 0.0), (0.27, 0.1), (0.3, 0.2), (0.26, 0.33), (0.14, 0.4), (0, 0.42)], around=32).warp(lambda p: p * [1.12, 1, 0.95])), "white")
    m.add(slant([(0, 0.11), (0.17, 0.11), (0.21, 0.145), (0.2, 0.25), (0.165, 0.28), (0, 0.28)], 0.12, 0.315), "glass")
    m.add(sh.tube([(0.3, 0.2, 0), (0.37, 0.2, 0)], 0.09, 20), "azure")
    m.add(sh.rod((0.35, 0.22, 0), (0.37, 0.52, -0.06), 0.012, 8), "gun")
    m.glow([sh.drum(0.045, 0.3, 0.335, "z", 14, at=(0.095, 0.195, 0)), sh.lathe([(0, -0.03), (0.026, -0.016), (0.026, 0.016), (0, 0.03)], around=8, at=(0.37, 0.53, -0.06))], CYAN)
    return m
