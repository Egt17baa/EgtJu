"""The hangar: its great door, the gate of the station with the room from which all is watched, and what works there by itself: the
crane, the arms that mend the ships, the fans of the air and the tug of the way of the ships. What moves is made around the point
on which it turns, or that its place gives: see src/levels/hangar_crew.gd."""
import numpy as np

from .. import shapes as sh
from ..model import again
from ..room_model import Piece, bolts, cube, half_of, hull, panels, side, slant
from .hall import CEILING, FLAT, _arch, _stripes

#: The pieces of this set, in the order in which they are made.
PIECES = ("portal", "shutter", "south", "rail", "bridge", "trolley", "load", "arm_base", "arm_upper", "arm_fore", "fan", "tug", "gate_ring")
_HALL = ((0, 1.6, 50), (-22, 1.6, 30), (22, 1.6, 30), (-22, 2, 8), (22, 2, 8), (0, 2, 12), (0, 8, 40), (-12, 2, 20), (12, 2, 20))
SEEN = {"portal": _HALL, "shutter": _HALL, "south": _HALL,
        "rail": ((-40, 1.6, 0), (-30, 1.6, -20), (-30, 1.6, 20), (-12, 1.6, 0), (-8, 1.6, 12), (-8, 1.6, -12)),
        "bridge": ((0, -12, -25), (0, -12, 25), (-20, -12, 10), (20, -12, 10), (-20, -12, -10), (20, -12, -10), (0, -12, 0), (0, -3, 30), (0, -3, -30))}
CYAN, WHITE, WARM, AMBER = 0, 1, 2, 3
#: How far the great door can come down from its frame, in metres.
DOOR = 6.5


def portal(_only=()):
    """The frame of the great door. x across the hall, from its middle, and z from the end of it: the hall is at +z."""
    m = Piece()
    m.part("frame", twin=True, share=0.55)
    m.add(slant(_arch(-0.4, 2.6), -3.4, 1.1), "wall")
    m.fine(lambda: [slant([(28.9, y), (26.0, y), (26.0, y + 0.07), (28.9, y + 0.07)], 1.08, 1.13) for y in (4.0, 8.0)]
           + [cube(x, x + 0.07, 18.45, 21.1, 1.08, 1.13, 0) for x in (2.0, 7.0, 12.0, 17.0)], "slate")
    m.fine(lambda: bolts([(x, y, 1.1) for x in (28.4, 26.9) for y in (4.5, 7.5, 8.5, 10.8)] + [(x, y, 1.1) for x in (0.8, 3.0, 6.0, 8.0, 11.0, 13.0, 16.0) for y in (18.9, 20.4)], (0, 0, 1), 0.11), "gun")
    m.add(slant(_arch(0.55, 1.05), 0.9, 1.3), "slate")
    m.glow(slant(_arch(1.22, 1.36), 1.05, 1.16), CYAN)
    # The rail of the door, thicker than a robot, and its light.
    m.part("rail", twin=True, share=0.7)
    m.add(slant(_arch(2.4, 3.5), 0.1, 0.75), "navy")
    m.add(slant(_arch(2.4, 3.5), -3.2, -1.1), "navy")
    m.add(slant(_arch(2.3, 2.9), -1.1, 0.1), "slate")
    m.glow(slant(_arch(3.38, 3.52), 0.36, 0.5), CYAN)
    # What is knocked: its feet.
    m.part("foot", twin=True, share=0.9)
    m.add(hull([(25.35, 0, -3.3), (29.2, 0, -3.3), (29.2, 0, 1.7), (25.35, 0, 1.7), (25.35, 2.0, -3.3), (29.2, 2.9, -3.3), (29.2, 2.9, 1.7), (25.35, 2.0, 1.7)]), "honey")
    m.fine(lambda: _stripes(25.4, 29.2, 0.08, 1.85, 1.7, 0.42, 0.9, 0.02), "ink")
    # The motors of the door, at its shoulders.
    m.part("motor", twin=True, share=0.9)
    m.add(sh.drum(1.25, 0.6, 1.75, axis="z", around=28, at=(FLAT - 0.9, CEILING - 2.3, 0)), "slate")
    m.add(sh.drum(0.85, 1.6, 2.0, axis="z", around=24, at=(FLAT - 0.9, CEILING - 2.3, 0)), "honey")
    m.fine(lambda: bolts([(FLAT - 0.9 + x, CEILING - 2.3 + y, 1.75) for x, y in sh.around(10, 1.04)], (0, 0, 1), 0.09), "steel")
    m.add(cube(10.5, FLAT - 1.6, CEILING - 2.55, CEILING - 2.1, 1.0, 1.5, 0.04), "steel")
    m.add(cube(9.6, 10.6, CEILING - 3.1, CEILING - 1.5, 0.9, 1.75, 0.08), "honey")
    return m


def shutter(_only=()):
    """The upper leaf of the great door, with its teeth. y: 0 at the lower edge of its frame; it goes up inside of it."""
    m = Piece()
    m.part("leaf", twin=True, share=0.55)
    wide = FLAT - 1.3
    top = DOOR + 0.6
    m.add(slant([(0, 0), (wide, 0), (wide + 0.2, 0), (wide + 0.2, top), (0, top)], -0.45, 0.25), "azure")
    for k, x in enumerate((0.35, 5.05, 9.75, 14.45)):
        m.add(slant([(x, 0.9), (x + 4.0, 0.9), (x + 4.0, top - 1.2), (x + 3.4, top - 0.6), (x, top - 0.6)], 0.2, 0.42), "navy")
    m.fine(lambda: [cube(x + 0.4, x + 3.6, y, y + 0.14, 0.4, 0.5, 0.03) for x in (0.35, 5.05, 9.75, 14.45) for y in (1.7, 2.2, 2.7)], "slate")
    # The corner that the frame has there.
    m.add(slant([(wide, 0.0), (wide + DOOR, -DOOR), (wide + DOOR, -DOOR + 1.0), (wide + DOOR, top), (wide, top)], -0.4, 0.2), "azure")
    m.part("teeth", twin=True, share=0.8)
    for x in (0.0, 4.7, 9.4, 14.1):
        m.add(slant([(x + 0.6, -0.95), (x + 3.2, -0.95), (x + 3.8, 0.0), (x + 3.8, 0.8), (x, 0.8), (x, 0.0)] if x else [(0, -0.95), (2.0, -0.95), (2.6, 0.0), (2.6, 0.8), (0, 0.8)], -0.55, 0.5), "honey")
        m.fine(lambda: _stripes(max(x, 0.0) + 0.1, x + (3.6 if x else 2.4), 0.05, 0.72, 0.5, 0.36, 0.35, 0.02), "ink")
    m.glow([cube(x + 1.2, x + 2.6, -0.62, -0.46, 0.46, 0.53, 0) for x in (0.0, 4.7, 9.4, 14.1)], AMBER)
    return m


def south(_only=()):
    """The other end: the gate that leads into the station and, over it, the room from which the hangar is watched. The hall is at +z, and the wall at 0."""
    m = Piece()
    m.part("gate", twin=True, share=0.8)
    half, high, cut = 7.5, 7.6, 1.6
    m.add(slant([(half, 0), (half + 1.6, 0), (half + 1.6, high + 0.6), (half + 0.4, high + 1.8), (0, high + 1.8), (0, high), (half - cut, high), (half, high - cut)], 0.0, 2.3), "wall")
    m.add(slant([(half + 0.05, 0), (half + 0.55, 0), (half + 0.55, high - cut + 0.2), (half - cut + 0.2, high + 0.55), (0, high + 0.55), (0, high + 0.05), (half - cut, high + 0.05), (half + 0.05, high - cut)], 2.2, 2.6), "slate")
    m.glow([cube(half + 0.68, half + 0.80, 1.5, high - cut + 0.3, 2.28, 2.34, 0), cube(0, half - cut + 0.3, high + 0.68, high + 0.80, 2.28, 2.34, 0)], CYAN)
    m.add(side([(1.5, 0), (3.0, 0), (3.0, 1.1), (2.6, 1.6), (1.5, 1.6)], half - 0.02, half + 1.5), "honey")
    m.fine(lambda: _stripes(half, half + 1.48, 0.08, 1.05, 3.0, 0.22, 0.3), "ink")
    m.part("leaf", twin=True, share=0.8)
    rows = np.linspace(0, high, 6)
    for k, (a, b) in enumerate(zip(rows, rows[1:])):
        over = max(b - (high - cut), 0.0)
        m.add(slant([(0, a + 0.04), (half, a + 0.04), (half, min(b, high - cut)), (half - over, b), (0, b)], 0.8, 1.2 + (0.12 if k % 2 else 0.0)), "azure" if k in (1, 2, 3) else "navy")
    m.add(cube(0, half, 0.06, 0.95, 1.1, 1.42, 0.03), "honey")
    m.fine(lambda: _stripes(0.0, half, 0.12, 0.9, 1.42, 0.42, 0.5), "ink")
    # The control room: who is behind its window sees it all. Its lights are on.
    m.part("room", twin=True, share=0.6)
    y0, y1, wide = 10.6, 14.4, 11.0
    m.add(cube(0, wide + 0.9, y0 - 0.9, y0, 0.2, 3.3, 0.1), "wall")
    m.add(cube(0, wide + 0.9, y1, y1 + 1.0, 0.2, 3.3, 0.1), "wall")
    m.add(cube(wide, wide + 0.9, y0, y1, 0.2, 3.1), "wall")
    m.add(cube(0, wide + 0.95, y0 - 0.5, y0 - 0.25, 3.2, 3.42, 0.03), "honey")
    m.add(cube(0, wide, y0, y1, 0.1, 0.2, 0), "cream")
    m.glow(cube(0.2, wide - 0.3, y1 - 0.14, y1 - 0.04, 1.0, 1.5, 0), WARM)
    m.add([cube(x - 0.1, x + 0.1, y0, y1, 2.5, 2.75, 0) for x in (1.38, 4.13, 6.88, 9.63)], "slate")
    m.add(side([(1.3, y0), (2.1, y0), (2.1, y0 + 0.7), (1.3, y0 + 1.15)], 0.3, wide - 0.5), "slate")
    m.add([cube(x, x + 1.7, y0 + 1.5, y0 + 2.6, 0.2, 0.32, 0.03) for x in (0.6, 3.4, 6.1, 8.8)], "ink")
    m.glow([cube(x + 0.1, x + 1.6, y0 + 1.6, y0 + 2.5, 0.3, 0.35, 0) for x in (0.6, 3.4, 6.1, 8.8)], CYAN)
    # The wall around it.
    m.part("wall", twin=True, share=0.45)
    m.add(panels((wide + 0.9, 16.5, 21.0, 25.0, 29.2), (5.88, 9.4, 12.6, 16.0), 0.1, 0.4), "wall")
    m.add(panels((half + 1.4, wide + 0.95), (5.88, 9.75), 0.1, 0.4), "wall")
    m.add(panels((0, 5.9, wide + 0.9), (15.4, 21.2), 0.1, 0.4), "wall")
    m.add(panels((wide + 0.9, 16.5, 21.0), (16.0, 21.2), 0.1, 0.4), "wall")
    m.add(slant([(21.0, 16.0), (27.5, 16.0), (27.5, 21.2), (21.0, 21.2)], 0.1, 0.4), "wall")
    m.add(panels((0, 5.9, wide + 0.9), (9.35, 9.75), 0.1, 0.6), "slate")
    for y in (10.2, 12.2, 14.2):
        m.add(cube(14.0, 24.5, y, y + 1.25, 0.3, 0.62, 0.05), "navy")
        m.glow(cube(14.6, 23.9, y + 0.42, y + 0.82, 0.6, 0.66, 0), WHITE)
    m.add(cube(0, 29.0, 16.6, 17.3, 0.3, 1.1, 0.06), "slate")
    return m


def rail(_only=()):
    """The rail of the cranes along a bay, and what holds it. The wall is towards +x, and the rail at x = 0 and y = 14."""
    m = Piece()
    m.part("rail", share=0.8)
    m.add(cube(-0.4, 0.4, 13.45, 13.62, -5.5, 5.5, 0), "slate")
    m.add(cube(-0.14, 0.14, 13.6, 14.1, -5.5, 5.5, 0), "navy")
    m.add(cube(-0.3, 0.3, 14.08, 14.28, -5.5, 5.5, 0), "steel")
    m.part("arm", share=0.8)
    m.add(slant([(-0.45, 13.5), (-0.1, 12.9), (3.0, 11.2), (3.0, 12.4), (2.0, 13.5)], 5.2, 5.8), "slate")
    return m


def bridge(_only=()):
    """The bridge of a crane: two beams as tall as a robot from a rail to the other. y = 0 at the top of the rails."""
    m = Piece()
    m.part("beam", twin=True, copies=(again(turn=("y", 180.0)),), share=0.6)
    m.add(hull([(0, 0.1, 0.72), (20.5, 0.1, 0.72), (20.5, 0.1, 1.30), (0, 0.1, 1.30), (0, 1.75, 0.72), (20.5, 1.75, 0.72), (20.5, 1.75, 1.30), (0, 1.75, 1.30)]), "honey")
    m.add(hull([(20.5, 0.1, 0.72), (23.9, 0.75, 0.72), (23.9, 0.75, 1.30), (20.5, 0.1, 1.30), (20.5, 1.75, 0.72), (23.9, 1.75, 0.72), (23.9, 1.75, 1.30), (20.5, 1.75, 1.30)]), "honey")
    m.add(cube(0, 24.0, 1.7, 1.86, 0.62, 1.42, 0), "slate")
    m.fine(lambda: [cube(x, x + 1.9, 0.5, 1.4, 1.27, 1.33, 0.02) for x in np.arange(0.6, 19.5, 2.7)], "amber")
    m.fine(lambda: _stripes(17.6, 20.3, 0.16, 1.66, 1.30, 0.4, 0.7, 0.02), "ink")
    m.fine(lambda: [cube(x - 0.05, x + 0.05, 0.15, 1.7, 1.28, 1.34, 0) for x in np.arange(0.3, 20.0, 2.7)], "slate")
    m.add(cube(0, 24.0, 1.84, 1.96, 0.82, 0.98, 0), "steel")
    m.part("end", twin=True, share=0.9)
    m.add(hull([(23.5, 0.05, -2.4), (25.1, 0.05, -2.4), (25.1, 0.05, 2.4), (23.5, 0.05, 2.4), (23.6, 1.5, -1.7), (25.0, 1.5, -1.7), (25.0, 1.5, 1.7), (23.6, 1.5, 1.7)]), "slate")
    m.add([sh.drum(0.42, 23.35, 23.6, axis="x", around=20, at=(0, 0.45, z)) for z in (-1.6, 1.6)], "honey")
    m.glow([cube(22.9, 23.3, 1.95, 2.3, z - 0.2, z + 0.2, 0) for z in (-1.02, 1.02)], AMBER)
    return m


def trolley(_only=()):
    """It goes along the bridge, and holds what hangs. y = 0 as in the bridge."""
    m = Piece()
    m.part("body", twin=True, share=0.9)
    m.add(cube(0, 1.5, 1.95, 2.95, -1.5, 1.5, 0.08), "white")
    m.add(cube(0, 1.52, 2.1, 2.4, -1.53, 1.53, 0), "honey")
    m.add(cube(0, 1.0, -0.6, 2.0, -0.5, 0.5, 0.06), "slate")
    m.add([sh.drum(0.24, 1.1, 1.3, axis="x", around=16, at=(0, 2.05, z)) for z in (-0.92, 0.92)], "gun")
    return m


def load(_only=()):
    """What hangs from it: its cables, its hook and an engine in its cradle. y = 0 as in the bridge, and it ends 4.7 metres under it."""
    m = Piece()
    m.part("cables", twin=True, copies=(again(turn=("y", 180.0)),))
    m.add(sh.rod((0.45, -0.5, 0.28), (0.45, -1.1, 0.28), 0.06, 8), "gun")
    m.add(sh.rod((0.5, -1.6, 0.3), (0.95, -2.4, 1.9), 0.06, 8), "gun")
    m.part("hook", twin=True, share=1.1)
    m.add(slant([(0, -1.9), (0.5, -1.8), (0.75, -1.5), (0.75, -1.15), (0.55, -0.95), (0, -0.95)], -0.45, 0.45), "honey")
    m.fine(lambda: _stripes(0, 0.72, -1.85, -1.0, 0.45, 0.16, 0.3), "ink")
    m.part("frame", twin=True, share=0.9)
    m.add(cube(0.75, 1.1, -2.65, -2.35, -2.6, 2.6, 0.03), "honey")
    m.add([cube(0, 1.0, -2.65, -2.35, z - 0.2, z + 0.2, 0.03) for z in (-1.9, 1.9)], "honey")
    m.part("engine", share=1.0)
    turned = lambda p: sh.lathe(p, axis="z", around=36, at=(0, -3.62, 0))
    m.add(turned([(0, -2.7), (0.7, -2.9), (0.88, -3.1), (1.02, -3.0), (1.1, -2.5), (1.1, -0.9), (0, -0.9)]), "white")
    m.add(turned([(0, -0.95), (1.0, -0.95), (1.0, 0.5), (0, 0.5)]), "slate")
    m.add([turned([(0.8, z), (1.12, z), (1.12, z + 0.24), (0.8, z + 0.24)]) for z in (-0.7, -0.15)], "copper")
    m.add(turned([(0, 0.45), (1.1, 0.45), (1.1, 1.5), (0.9, 2.0), (0, 2.0)]), "azure")
    m.add(turned([(0, 1.9), (0.55, 1.9), (0.68, 2.3), (1.0, 3.2), (0.88, 3.2), (0.5, 2.3), (0, 2.3)]), "gun")
    m.fine(lambda: [turned([(1.08, z), (1.12, z), (1.12, z + 0.07), (1.08, z + 0.07)]) for z in (-2.2, -1.4, 0.8, 1.2)], "slate")
    return m


def arm_base(_only=()):
    """What holds an arm to the roof, and turns with it: y = 0 is its shoulder, and the roof is at 6."""
    m = Piece()
    m.part("mast", twin=True, share=0.8)
    m.add(half_of(sh.lathe([(0, 2.1), (0.42, 2.1), (0.42, 5.4), (0.8, 5.75), (0.8, 6.3), (0, 6.3)], around=24)), "white")
    m.add([half_of(sh.lathe([(0.3, y), (0.48, y), (0.48, y + 0.28), (0.3, y + 0.28)], around=24)) for y in (2.9, 4.2)], "honey")
    m.part("base", twin=True, share=1.0)
    m.add(half_of(sh.drum(0.95, 1.25, 2.2, around=28)), "slate")
    m.add(half_of(sh.drum(0.78, 0.55, 1.3, around=28)), "honey")
    m.add(slant([(0.34, -0.45), (0.75, -0.45), (0.75, 0.9), (0.34, 0.9)], -0.45, 0.45), "white")
    m.add(sh.drum(0.42, 0.7, 0.9, axis="x", around=20), "slate")
    m.glow(cube(0, 0.3, 0.72, 0.9, 0.74, 0.80, 0), CYAN)
    return m


#: How long each part of an arm is.
UPPER, FORE = 4.2, 3.6


def arm_upper(_only=()):
    """From the shoulder, at the origin, down to the elbow."""
    m = Piece()
    m.part("upper", twin=True, share=1.0)
    m.add(sh.drum(0.5, -0.32, 0.32, axis="x", around=22), "slate")
    m.add(hull([(0, -0.1, -0.42), (0.28, -0.1, -0.42), (0.28, -0.1, 0.42), (0, -0.1, 0.42), (0, -UPPER + 0.2, -0.28), (0.24, -UPPER + 0.2, -0.28), (0.24, -UPPER + 0.2, 0.28), (0, -UPPER + 0.2, 0.28)]), "white")
    m.add(cube(0, 0.3, -2.1, -1.2, -0.4, 0.38, 0.03), "honey")
    m.add(sh.rod((0.0, -0.3, 0.62), (0.0, -1.9, 0.52), 0.15, 12), "slate")
    m.add(sh.rod((0.0, -1.9, 0.52), (0.0, -3.4, 0.36), 0.085, 10), "steel")
    m.add(sh.drum(0.4, -0.42, 0.42, axis="x", around=20, at=(0, -UPPER, 0)), "slate")
    m.fine(lambda: bolts([(0.42, -UPPER + x, y) for x, y in sh.around(6, 0.28)], (1, 0, 0), 0.05), "steel")
    return m


def arm_fore(_only=()):
    """From the elbow, at the origin, down to its tool."""
    m = Piece()
    m.part("fore", twin=True, share=1.0)
    m.add(hull([(0, 0.1, -0.3), (0.2, 0.1, -0.3), (0.2, 0.1, 0.3), (0, 0.1, 0.3), (0, -2.6, -0.17), (0.15, -2.6, -0.17), (0.15, -2.6, 0.17), (0, -2.6, 0.17)]), "honey")
    m.add(cube(0, 0.22, -1.3, -0.9, -0.3, 0.3, 0.03), "slate")
    m.add(sh.drum(0.24, -2.75, -2.45, around=18), "slate")
    m.add(sh.lathe([(0, -2.7), (0.17, -2.7), (0.17, -3.2), (0.07, -3.4), (0.07, -FORE), (0, -FORE)], around=14), "gun")
    m.add(sh.tube(sh.curve([(0, -0.3, 0.42), (0, -1.3, 0.55), (0, -2.3, 0.4), (0, -2.9, 0.12)], 8), 0.06, 8), "ink")
    m.glow(sh.lathe([(0.18, -2.98), (0.20, -2.98), (0.20, -2.86), (0.18, -2.86)], around=12), CYAN)
    return m


def fan(_only=()):
    """Of the mouths of the air, around z."""
    m = Piece()
    m.part("hub", share=1.0)
    m.add(sh.drum(0.34, -0.1, 0.22, axis="z", around=16), "honey")
    m.part("blade", copies=[again(turn=("z", 60.0 * k)) for k in range(1, 6)], share=1.0)
    m.add(hull([(0.25, -0.16, 0.10), (1.5, -0.50, 0.14), (1.5, 0.34, -0.10), (0.25, 0.16, -0.06), (0.25, -0.16, 0.15), (1.5, -0.50, 0.18), (1.5, 0.34, -0.06), (0.25, 0.16, -0.01)]), "white")
    return m


def tug(_only=()):
    """What goes by out there: a tug, short and strong, with its train of containers behind it. It looks at -z; 27 metres long."""
    m = Piece()
    m.part("body", twin=True, share=0.9)
    m.add(hull([(0, -1.3, -2.2), (1.5, -1.3, -2.2), (1.8, -1.3, 3.0), (0, -1.3, 3.0), (0, 1.1, -1.9), (1.2, 1.1, -1.9), (1.5, 1.4, 3.0), (0, 1.4, 3.0)]), "honey")
    m.add(hull([(0, 0.9, -1.9), (1.05, 0.9, -1.9), (1.05, 0.9, 0.6), (0, 0.9, 0.6), (0, 2.2, -1.1), (0.8, 2.2, -1.1), (0.8, 2.2, 0.4), (0, 2.2, 0.4)]), "white")
    m.add(hull([(0, 1.15, -1.82), (0.85, 1.15, -1.82), (0.7, 2.0, -1.28), (0, 2.0, -1.28), (0, 1.15, -1.9), (0.85, 1.15, -1.9), (0.7, 2.0, -1.36), (0, 2.0, -1.36)]), "glass")
    m.glow(cube(0.4, 1.3, -1.0, -0.5, -2.3, -2.15, 0), WHITE)
    m.part("engine", twin=True, share=0.9)
    turned = lambda p: sh.lathe(p, axis="z", around=24, at=(2.75, 0.1, 0))
    m.add(turned([(0, -0.6), (0.7, -0.6), (1.05, -0.2), (1.05, 2.4), (0, 2.4)]), "slate")
    m.add(turned([(0.8, 0.5), (1.1, 0.5), (1.1, 1.3), (0.8, 1.3)]), "white")
    m.add(turned([(0.5, 2.3), (0.8, 2.3), (1.05, 3.6), (0.95, 3.6), (0.6, 2.4), (0.5, 2.4)]), "gun")
    m.glow(turned([(0, 2.5), (0.95, 3.4), (0.95, 3.46), (0, 2.56)]), CYAN)
    m.add(cube(1.4, 2.2, -0.2, 0.4, 0.2, 2.0, 0), "slate")
    # The train: a beam with a pair of containers on each side.
    m.part("train", twin=True, share=0.8)
    m.add(cube(0, 0.5, -0.5, 0.5, 2.9, 24.0, 0), "slate")
    m.glow(cube(0.46, 0.54, -0.12, 0.12, 4.0, 23.5, 0), AMBER)
    for z, coat in ((5.0, "teal"), (11.6, "honey"), (18.2, "azure")):
        m.add(cube(0.7, 3.6, -1.5, 1.5, z, z + 5.8, 0.04), coat)
        m.add([cube(0.66, 3.66, -1.56, 1.56, a, a + 0.4, 0.02) for a in (z + 0.3, z + 5.1)], "slate")
        m.add(cube(3.56, 3.66, -0.9, 0.9, z + 2.2, z + 3.6, 0), "cream")
    return m


def gate_ring(_only=()):
    """A gate of the way of the ships: a ring of plates and light. Seen from +z, half of it."""
    m = Piece()
    m.part("ring", twin=True, share=0.6)
    line = [(0, -11.5), (18, -11.5), (23, -6.5), (23, 6.5), (16.5, 13), (0, 13)]
    inner = [(0, -10.1), (17.3, -10.1), (21.6, -5.8), (21.6, 5.9), (15.9, 11.6), (0, 11.6)]
    m.add(slant(line + inner[::-1], -0.9, 0.9), "wall")
    for (a, b), (c, d) in (((23.6, -4.5), (21.2, -2.5)), ((23.6, 2.5), (21.2, 4.5))):
        m.add(cube(c, a, b, d, -1.4, 1.4, 0.05), "honey")
    k = 0.45
    mid = [tuple(np.array(a) * (1 - k) + np.array(b) * k) for a, b in zip(line, inner)]
    near = [tuple(np.array(a) * (1 - k - 0.28) + np.array(b) * (k + 0.28)) for a, b in zip(line, inner)]
    m.glow(slant(mid + near[::-1], 0.86, 0.96), CYAN)
    return m
